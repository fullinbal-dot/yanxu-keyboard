#!/usr/bin/env node
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const html = fs.readFileSync(path.join(root, 'SayboardKeyboard/Standalone/MicrophoneCapture.html'), 'utf8');
const productionScript = html.match(/<script>([\s\S]*?)<\/script>/)[1];
const deferred = () => {
  let resolve, reject;
  const promise = new Promise((yes, no) => { resolve = yes; reject = no; });
  return { promise, resolve, reject };
};
const flush = async () => { for (let i = 0; i < 8; i++) await Promise.resolve(); };

function browser({ deferResume = false, deferClose = false } = {}) {
  const messages = [], requests = [], contexts = [], listeners = {};
  function track() {
    return { stops: 0, onended: null, onmute: null, stop() { this.stops++; } };
  }
  function stream() {
    const tracks = [track(), track()];
    return { tracks, getTracks: () => tracks };
  }
  class AudioContext {
    constructor() {
      this.sampleRate = 48000;
      this.state = 'suspended';
      this.destination = {};
      this.resumeRequest = deferred();
      this.closeRequest = deferred();
      this.closeCalls = 0;
      contexts.push(this);
    }
    resume() {
      if (!deferResume) { this.state = 'running'; return Promise.resolve(); }
      return this.resumeRequest.promise.then(() => { if (this.state !== 'closed') this.state = 'running'; });
    }
    close() {
      this.closeCalls++;
      this.state = 'closed';
      return deferClose ? this.closeRequest.promise : Promise.resolve();
    }
    createMediaStreamSource(input) {
      this.source = { input, disconnects: 0, connect() {}, disconnect() { this.disconnects++; } };
      return this.source;
    }
    createScriptProcessor() {
      this.processor = { onaudioprocess: null, disconnects: 0, connect() {}, disconnect() { this.disconnects++; } };
      return this.processor;
    }
  }
  const sandbox = {
    window: { webkit: { messageHandlers: { capture: { postMessage(message) { messages.push(message); } } } },
      addEventListener(name, fn) { listeners[name] = fn; } },
    navigator: { mediaDevices: { getUserMedia(constraints) {
      const request = deferred(); requests.push({ ...request, constraints }); return request.promise;
    } } },
    AudioContext,
    btoa: text => Buffer.from(text, 'binary').toString('base64'),
    Uint8Array,
  };
  const context = vm.createContext(sandbox);
  vm.runInContext(productionScript, context, { filename: 'production-MicrophoneCapture.html' });
  const call = (name, id) => vm.runInContext(`${name}(${id === undefined ? '' : id})`, context);
  const types = type => messages.filter(message => message.type === type);
  const idle = () => assert.equal(vm.runInContext('active === null', context), true);
  const released = (input, audio) => {
    input.tracks.forEach(value => assert.ok(value.stops >= 1, 'every acquired track stopped'));
    if (audio) {
      assert.equal(audio.state, 'closed');
      assert.ok(audio.closeCalls >= 1);
      if (audio.processor) assert.equal(audio.processor.onaudioprocess, null);
      if (audio.source) assert.ok(audio.source.disconnects >= 1);
    }
  };
  return { messages, requests, contexts, listeners, stream, call, types, idle, released };
}

async function open(b, id = 1) {
  const starting = b.call('startCapture', id);
  await flush();
  const input = b.stream();
  b.requests.at(-1).resolve(input);
  await starting;
  return { input, audio: b.contexts.at(-1) };
}

const tests = [
  ['loading page is idle and does not request a microphone', async () => {
    const b = browser();
    assert.equal(b.requests.length, 0); assert.equal(b.contexts.length, 0); b.idle();
    assert.equal(b.types('ready').length, 1);
  }],
  ['normal capture emits exact Float32 bytes and stop releases all resources', async () => {
    const b = browser(); const { input, audio } = await open(b);
    const samples = new Float32Array([0, 0.25, -0.5, 1]);
    const deliver = audio.processor.onaudioprocess;
    deliver({ inputBuffer: { getChannelData: () => samples } });
    const message = b.types('audio')[0];
    assert.equal(message.sampleRate, 48000);
    assert.equal(message.id, 1);
    assert.deepEqual(Buffer.from(message.samples, 'base64'), Buffer.from(samples.buffer));
    const stopping = b.call('stopCapture', 1);
    b.released(input, audio); b.idle();
    await stopping;
    assert.equal(b.types('stopped').length, 1);
    deliver({ inputBuffer: { getChannelData: () => samples } });
    assert.equal(b.types('audio').length, 1, 'late callback emits no audio');
  }],
  ['release before the first await prevents even requesting a microphone', async () => {
    const b = browser(); const starting = b.call('startCapture', 1);
    await b.call('stopCapture', 1); await starting;
    assert.equal(b.requests.length, 0); assert.equal(b.types('started').length, 0); b.idle();
  }],
  ['release while permission is pending stops late tracks and never starts context', async () => {
    const b = browser(); const starting = b.call('startCapture', 1); await flush();
    await b.call('stopCapture', 1);
    const input = b.stream(); b.requests[0].resolve(input); await starting;
    b.released(input); b.idle();
    assert.equal(b.contexts.length, 0); assert.equal(b.types('started').length, 0);
    assert.equal(b.types('stopped').length, 1);
  }],
  ['cancel while permission is pending releases late tracks without stopped delivery', async () => {
    const b = browser(); const starting = b.call('startCapture', 1); await flush();
    await b.call('cancelCapture');
    const input = b.stream(); b.requests[0].resolve(input); await starting;
    b.released(input); b.idle();
    assert.equal(b.types('started').length, 0); assert.equal(b.types('stopped').length, 0);
  }],
  ['release then press again: newer permission can finish before older permission', async () => {
    const b = browser(); const first = b.call('startCapture', 1); await flush();
    await b.call('stopCapture', 1);
    const second = b.call('startCapture', 2); await flush();
    const newer = b.stream(); b.requests[1].resolve(newer); await second;
    const older = b.stream(); b.requests[0].resolve(older); await first;
    b.released(older);
    assert.deepEqual(b.types('started').map(x => x.id), [2]);
    newer.tracks.forEach(value => assert.equal(value.stops, 0));
    await b.call('stopCapture', 1); // A stale stop must not release the new capture.
    newer.tracks.forEach(value => assert.equal(value.stops, 0));
    await b.call('stopCapture', 2); b.released(newer, b.contexts[0]); b.idle();
  }],
  ['cancel then press again: older permission can finish before newer permission', async () => {
    const b = browser(); const first = b.call('startCapture', 1); await flush();
    await b.call('cancelCapture');
    const second = b.call('startCapture', 3); await flush();
    const older = b.stream(); b.requests[0].resolve(older); await first; b.released(older);
    const newer = b.stream(); b.requests[1].resolve(newer); await second;
    assert.deepEqual(b.types('started').map(x => x.id), [3]);
    await b.call('cancelCapture'); b.released(newer, b.contexts[0]); b.idle();
  }],
  ['release while AudioContext resume is pending cannot announce a late start', async () => {
    const b = browser({ deferResume: true }); const starting = b.call('startCapture', 1); await flush();
    const input = b.stream(); b.requests[0].resolve(input); await flush();
    const audio = b.contexts[0];
    await b.call('stopCapture', 1); b.released(input, audio);
    audio.resumeRequest.resolve(); await starting;
    assert.equal(b.types('started').length, 0); b.released(input, audio); b.idle();
  }],
  ['pagehide cancels an unresolved permission request', async () => {
    const b = browser(); const starting = b.call('startCapture', 1); await flush();
    await b.listeners.pagehide();
    const input = b.stream(); b.requests[0].resolve(input); await starting;
    b.released(input); b.idle(); assert.equal(b.types('started').length, 0);
  }],
  ['system interruption releases tracks and context before reporting stopped capture', async () => {
    const b = browser(); const { input, audio } = await open(b);
    await input.tracks[0].onmute();
    b.released(input, audio); b.idle(); assert.equal(b.types('interrupted').length, 1);
  }],
  ['permission rejection reports failure without opening an audio context', async () => {
    const b = browser(); const starting = b.call('startCapture', 1); await flush();
    b.requests[0].reject(new Error('simulated denial')); await starting;
    assert.equal(b.types('failed').length, 1); assert.equal(b.contexts.length, 0); b.idle();
  }],
  ['active cancel releases immediately and sends no insertion-ready stop event', async () => {
    const b = browser(); const { input, audio } = await open(b);
    const cancelling = b.call('cancelCapture'); b.released(input, audio); await cancelling;
    assert.equal(b.types('stopped').length, 0); b.idle();
  }],
  ['a new press can start while an earlier context close promise is pending', async () => {
    const b = browser({ deferClose: true }); const first = await open(b, 1);
    const stopping = b.call('stopCapture', 1); b.released(first.input, first.audio);
    const second = await open(b, 2);
    first.audio.closeRequest.resolve(); await stopping;
    second.input.tracks.forEach(value => assert.equal(value.stops, 0));
    const finalStop = b.call('stopCapture', 2); b.released(second.input, second.audio);
    second.audio.closeRequest.resolve(); await finalStop; b.idle();
    assert.deepEqual(b.types('started').map(x => x.id), [1, 2]);
  }],
];

let failed = 0;
for (const [name, run] of tests) {
  try { await run(); console.log(`PASS ${name}`); }
  catch (error) { failed++; console.error(`FAIL ${name}\n${error.stack}`); }
}
console.log(`${tests.length - failed}/${tests.length} production-script VM cases passed`);
if (failed) process.exitCode = 1;
