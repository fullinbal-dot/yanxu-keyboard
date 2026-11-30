# Local processing, permissions and data

[English home](../../README.en.md) · [简体中文](../zh-CN/privacy.md)

This page describes the current developer preview's dictation path and data boundaries. It documents the implementation and existing observations, not a complete independent security audit.

## Data flow

```text
Local WebKit page in the keyboard (capture while held)
  → AU inference extension on the same device
  → Audio8 or SenseVoice transcription → Qwen text cleanup (when enabled)
  → Keyboard inserts into the current field
  → Optional local text history according to your settings
```

The main app, keyboard and AU extension are separate processes on the same iPhone/iPad. The main app provides settings, model status and history. The Mac prepares and imports models, and builds and signs the app. Dictation runs on the device.

Releasing, cancelling or leaving the keyboard releases capture resources. Recognition and cleanup process samples already captured. Waiting for the result does not require continued recording, a floating window or a 15-minute idle microphone session.

## Permissions and capabilities

| Permission or capability | Current purpose |
| --- | --- |
| Microphone | Audio capture while the user holds the recording control |
| Keyboard Allow Full Access | Shared-container access and cooperation between the keyboard, main app and extension |
| App Group | Local shared settings, model paths, text history and technical information |
| `inter-app-audio` on the main app/keyboard | AU-host discovery and access to the on-device inference extension |

Full Access is a broad system capability. Its presence is not evidence of an upload, and it should not be described as making network access technically impossible. The current automatic dictation pipeline has no step that uploads recordings or transcripts to a remote recognition service.

Xcode, Apple accounts and device signing may communicate with Apple. Initial dependencies and model files also require network access. Development/installation networking and local inference at runtime are separate matters.

## Audio, text and logs

| Data | Current handling |
| --- | --- |
| New recording samples | Processed in memory between local processes; no recording file is created for retained history |
| Final inserted text | Written to local shared history by default, with a one-week retention policy |
| Technical records | DEBUG builds record local states, stages, character counts, timing and errors; Release does not write this DEBUG log |
| Model weights | Prepared on the Mac and stored on the device. Audio8 installs with the inference extension. Imported models use local containers, and the shared model directory is excluded from backups. |

One week is the app's retention policy. Expired records are removed when app operations apply that policy; this is not a promise that the system schedules deletion at precisely hour 168. You can change retention settings or delete text records in the main app. New history has no audio player.

History uses system file protection, but “local storage” does not mean “never written to disk” or “never backed up.” The current text-history file is not independently excluded from system backups. iCloud/computer backup behavior depends on system and backup settings. Backup exclusion on the shared model and DEBUG-log directories does not prove that history is also excluded.

Local diagnostic logs rotate at a size limit. Review excerpts before sharing: technical information may include paths, request identifiers or environment details. Share only the necessary portions you are comfortable disclosing.

## Clipboard and editor context

Automatic dictation does not read the clipboard or surrounding editor text as model context. The keyboard still uses the system text proxy for insertion, backspace, clearing and cursor operations you request. That is distinct from automatically collecting the editor's full contents.

An existing option can write the final result to the clipboard. Writing is distinct from automatic reading; leave this option off if you do not need it. Once written, text is subject to system clipboard behavior and other apps that can access it.

## Cleanup and fallback

The prompt asks the model to preserve the dictation, but results may change meaning, numbers or proper nouns. A separate semantic veto does not block a nonempty cleanup result. Technical failure, timeout or blank cleanup may return an available transcript. Cancellation or a changed input field does not authorize forcing the fallback into a different field.

This is not an accuracy guarantee. Review the result before sending, submitting or publishing it.

## Reports and submitted materials

There is no automatic step that uploads dictation, history or a diagnostic bundle. A report can include app version, device model, OS, reproduction steps and relevant errors. Do not submit Apple credentials, private keys, provisioning profiles, full personal history or recordings of others without their consent.
