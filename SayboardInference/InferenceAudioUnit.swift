import AudioToolbox
import AVFoundation
import CoreAudioKit
import Foundation

/// No render engine, input tap, or recording permission is used by this target.
final class InferenceAudioUnitFactory: AUViewController, AUAudioUnitFactory {
  override func loadView() {
    self.view = UIView()
  }

  nonisolated func createAudioUnit(with componentDescription: AudioComponentDescription) throws -> AUAudioUnit {
    DiagnosticLog.write("standalone/au: factory requested")
    return try InferenceAudioUnit(componentDescription: componentDescription, options: [])
  }
}

final class InferenceAudioUnit: AUAudioUnit, @unchecked Sendable {
  private var inputBusArray: AUAudioUnitBusArray!
  private var outputBusArray: AUAudioUnitBusArray!
  private let inferenceChannel = InferenceMessageChannel()

  override init(componentDescription: AudioComponentDescription,
                options: AudioComponentInstantiationOptions = []) throws {
    try super.init(componentDescription: componentDescription, options: options)
    guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32,
      sampleRate: 16_000, channels: 1, interleaved: false) else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(kAudioUnitErr_FormatNotSupported))
    }
    self.inputBusArray = AUAudioUnitBusArray(audioUnit: self, busType: .input,
      busses: [try AUAudioUnitBus(format: format)])
    self.outputBusArray = AUAudioUnitBusArray(audioUnit: self, busType: .output,
      busses: [try AUAudioUnitBus(format: format)])
    DiagnosticLog.write("standalone/au: instance initialized")
  }

  override var inputBusses: AUAudioUnitBusArray { self.inputBusArray }
  override var outputBusses: AUAudioUnitBusArray { self.outputBusArray }

  override func messageChannel(for channelName: String) -> any AUMessageChannel {
    DiagnosticLog.write("standalone/au: channel requested=\(channelName)")
    guard channelName == StandaloneContract.channelName else { return super.messageChannel(for: channelName) }
    return self.inferenceChannel
  }

  override var internalRenderBlock: AUInternalRenderBlock {
    { _, _, _, _, _, _, _ in kAudioUnitErr_NoConnection }
  }
}

/// RPC replies are snapshots; inference never runs inside a synchronous channel call.
final class InferenceMessageChannel: NSObject, AUMessageChannel, @unchecked Sendable {
  var callHostBlock: CallHostBlock?
  private struct State {
    var requestID: String?
    var phase = StandaloneContract.Phase.ready
    var text: String?
    var original: String?
    var error: String?
    var collector = StandalonePCMCollector()

    var reply: [AnyHashable: Any] {
      var value: [AnyHashable: Any] = ["phase": self.phase.rawValue]
      if let requestID { value["requestID"] = requestID }
      if let text { value["text"] = text }
      if let original { value["original"] = original }
      if let error { value["error"] = error }
      return value
    }
  }

  private let lock = NSLock()
  private var state = State()
  @MainActor private var worker: StandaloneInferenceWorker?

  func callAudioUnit(_ message: [AnyHashable: Any]) -> [AnyHashable: Any] {
    guard let commandName = message["command"] as? String,
          let command = StandaloneContract.Command(rawValue: commandName) else {
      return ["phase": "failed", "error": "unknownCommand"]
    }
    let requestID = message["requestID"] as? String
    if command != .audio && command != .poll {
      DiagnosticLog.write("standalone/au: command=\(command.rawValue)")
    }
    switch command {
    case .ping, .poll:
      return self.lock.withLock { self.state.reply }
    case .begin:
      guard let requestID, UUID(uuidString: requestID) != nil else {
        return ["phase": "failed", "error": "invalidRequestID"]
      }
      return self.lock.withLock {
        self.state = State(requestID: requestID, phase: .recording)
        return self.state.reply
      }
    case .audio:
      return self.lock.withLock {
        guard self.state.requestID == requestID, self.state.phase == .recording else {
          return ["phase": "failed", "error": "inactiveRequest"]
        }
        guard let data = message["audio"] as? Data,
              let sampleRate = message["sampleRate"] as? Double,
              self.state.collector.append(data, sampleRate: sampleRate) else {
          self.state.phase = .failed
          self.state.error = "invalidAudio"
          return self.state.reply
        }
        return self.state.reply
      }
    case .finish:
      let captured: (String, [Float])? = self.lock.withLock {
        guard let requestID, self.state.requestID == requestID, self.state.phase == .recording else { return nil }
        self.state.phase = .recognizing
        let samples = self.state.collector.samples
        self.state.collector = StandalonePCMCollector()
        return (requestID, samples)
      }
      if let (requestID, samples) = captured {
        Task { @MainActor [weak self] in
          guard let self, self.isCurrent(requestID) else { return }
          if self.worker == nil { self.worker = StandaloneInferenceWorker() }
          self.worker?.start(requestID: requestID, samples: samples, channel: self)
        }
      }
      return self.lock.withLock { self.state.reply }
    case .cancel, .release:
      let cancellation: (accepted: Bool, requestID: String?) = self.lock.withLock {
        guard requestID == nil || self.state.requestID == requestID else { return (false, nil) }
        let old = self.state.requestID
        self.state = State()
        return (true, old)
      }
      guard cancellation.accepted else { return self.lock.withLock { self.state.reply } }
      Task { @MainActor [weak self] in
        guard let self else { return }
        self.worker?.cancel(requestID: cancellation.requestID, releaseModels: command == .release)
      }
      return self.lock.withLock { self.state.reply }
    }
  }

  func isCurrent(_ requestID: String) -> Bool {
    self.lock.withLock { self.state.requestID == requestID }
  }

  func update(_ requestID: String, phase: StandaloneContract.Phase,
              original: String? = nil, text: String? = nil, error: String? = nil) {
    self.lock.withLock {
      guard self.state.requestID == requestID else { return }
      self.state.phase = phase
      if let original { self.state.original = original }
      if let text { self.state.text = text }
      self.state.error = error
    }
  }
}

/// Converts float32 mono chunks to 16 kHz while carrying interpolation position
/// across RPC boundaries. All recording audio remains in memory only.
private struct StandalonePCMCollector {
  var samples = [Float]()
  private var sourceRate: Double?
  private var lastSample: Float?
  private var position = 0.0

  mutating func append(_ data: Data, sampleRate: Double) -> Bool {
    guard sampleRate.isFinite, sampleRate > 0,
          data.count.isMultiple(of: MemoryLayout<Float>.size) else { return false }
    let input = data.withUnsafeBytes { bytes in
      (0..<(data.count / MemoryLayout<Float>.size)).map {
        bytes.loadUnaligned(fromByteOffset: $0 * MemoryLayout<Float>.size, as: Float.self)
      }
    }
    guard input.allSatisfy(\.isFinite) else { return false }
    guard !input.isEmpty else { return true }
    if sampleRate == 16_000 {
      self.samples.append(contentsOf: input)
      self.lastSample = nil
      self.position = 0
      self.sourceRate = sampleRate
      return true
    }
    if self.sourceRate != sampleRate {
      self.sourceRate = sampleRate
      self.lastSample = nil
      self.position = 0
    }
    let joined = self.lastSample.map { [$0] + input } ?? input
    let step = sampleRate / 16_000
    while self.position < Double(joined.count - 1) {
      let index = Int(self.position)
      let fraction = Float(self.position - Double(index))
      self.samples.append(joined[index] + fraction * (joined[index + 1] - joined[index]))
      self.position += step
    }
    self.position -= Double(joined.count - 1)
    self.lastSample = joined.last
    return true
  }
}
