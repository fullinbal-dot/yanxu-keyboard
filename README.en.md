[简体中文](README.md) · English

<p align="center"><img src="assets/logos-icon.png" width="128" alt="Yanxu · Logos icon"></p>

# Yanxu · Logos

An on-device voice keyboard for iPhone and iPad, focused on Mandarin dictation with some English. **Hold to speak, then release to transcribe and clean up the text locally before inserting it into the current field.**

This is an independent derivative of [Altboard](https://github.com/Altboard/Altboard). The current **0.2.0 developer preview** is intended for people who can build, sign and install the app themselves.

## What it does

- Audio8 0.1B (CPU) is the default local speech engine. Switch to SenseVoiceSmall FP32 (CPU) in the main app. Qwen3.5 0.8B automatic cleanup has its own switch.
- Hold to record and release to stop microphone capture; recognition and cleanup continue without recording.
- A keyboard and a separate on-device inference extension, without Picture in Picture or an idle recording session.
- Direct insertion of nonempty cleanup results; technical cleanup failures can fall back to the available transcript.
- One week of text-only history by default, with no retained recording files.
- A transparent Greek-key background and distinct recording, recognition, cleanup and completion states.
- The iPad layout has a globe key in the bottom row. iPhone uses the system globe. In both regular and symbol layouts, the clear key is on the left of the second-to-last row and backspace supports hold-to-repeat.

Developers prepare Audio8 on the Mac before building. Xcode embeds it in the on-device inference extension. Developers import SenseVoice and Qwen from the Mac after installation. The app has no model download, recommendation catalog or manual rewrite menu.

## Status and limitations

This release uses the Audio8 CPU path and keyboard layout from internal build 46. The public app version is 0.2.0 (build 2). The earlier internal build 41 exercised SenseVoice, 0.8B cleanup and insertion on an iPhone 15 Pro and iPad mini 7. The table shows short samples from build 41. See [validation](docs/validation.md) for the scope of the public build checks and device testing.

| Device samples | Release to insertion | Scope |
| --- | --- | --- |
| iPhone 15 Pro | 14.504 seconds | One first-load short utterance, including about 8.85 seconds to load the text model |
| iPad mini 7 | 16.155 / 3.734 seconds | Two short utterances; microphone capture stopped about 0.18 seconds after release |

These are **individual samples, not averages or long-term stability guarantees**. Initial loading can be noticeably slower. Long recordings, calls, locking, field changes, different editors, complete offline operation and broader mixed-language content still need testing. Device tests used iOS / iPadOS 27.2.1; the deployment target is not evidence that every older supported OS has been tested.

When automatic cleanup is enabled, the app uses the selected local cleanup model. The tested option is 0.8B. The optional 2B model remains a research item without successful inference acceptance; on the iPhone, an existing memory preflight previously prevented loading and returned the original transcript.

## Build and install

You need a Mac, Xcode, your own Apple account and a real iPhone or iPad. A free Personal Team provisioning profile expires seven days after issuance. Renew it in Xcode by rebuilding and installing over the existing app. After initial pairing, Xcode can also update the device over the same local network if it can reach the device.

1. Follow the [build and installation guide](docs/en/build.md) to prepare the runtimes and Audio8 model, then configure your own signing identity and identifiers.
2. Build and install the main app, keyboard and inference extension together, add the keyboard in Settings and grant microphone access.
3. Use the [model guide](docs/en/models.md) to import the SenseVoice fallback model or Qwen cleanup model as needed.
4. Switch to “Logos” in a regular text field, hold the central button to speak and release to wait for the result.

No universal IPA, App Store download or computer-free installation is offered. Self-built versions do not require an in-app feature purchase.

## Local processing and permissions

The main app, keyboard and inference extension all run on the current device. Dictation does not automatically read the clipboard or surrounding editor text, and the pipeline has no step that uploads recordings or transcripts to a recognition service. See [privacy and permissions](docs/en/privacy.md) for microphone access, Full Access, shared storage, AU hosting, history, system backups and optional clipboard writing.

The cleanup prompt asks the model to preserve meaning, but there is no semantic veto that rejects a nonempty cleanup result. Review the output yourself, especially names, numbers, negation and English proper nouns.

## Languages and models

Current testing focuses on Mandarin and some English. The README is maintained in Chinese and English; other inherited interface translations do not imply active maintenance or speech-quality validation for those languages. Model versions, sources, separate licenses and import instructions are in the [model guide](docs/en/models.md).

## Credits and license

- Based on Altboard baseline `f4e77949cb891f26cf234a0a074d78d14a3450dd`; technical directories retain the `Sayboard` names.
- KeyVox informed the on-demand capture and local AU process design. Relevant notices and credits are retained for code actually adopted.
- The project follows the upstream **GPL version 3 or later**; see [LICENSE](LICENSE). Third-party code, runtimes, models and visual assets have their own notices in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

The pinned Audio8 SDK source is available under Apache-2.0. The separate Audio8 model is CC BY-NC 4.0 and is prepared by the developer on a Mac. See [model licenses and provenance](docs/model-licenses.md).

## Feedback and contributions

Chinese and English reports are welcome in [this repository’s Issues](https://github.com/fullinbal-dot/yanxu-keyboard/issues), along with fixes and documentation improvements. Read [CONTRIBUTING.md](CONTRIBUTING.md) and include the version, device model, OS and reproduction steps. Do not submit personal recordings, full history, Apple credentials or signing materials.

[Changelog](CHANGELOG.md) · [Build guide](docs/en/build.md) · [Models](docs/en/models.md) · [Privacy and permissions](docs/en/privacy.md)

[验证记录 / Validation](docs/validation.md)
