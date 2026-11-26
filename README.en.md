[简体中文](README.md) · English

<p align="center"><img src="assets/logos-icon.png" width="128" alt="Yanxu · Logos icon"></p>

# Yanxu · Logos

An on-device voice keyboard for iPhone and iPad, focused on Mandarin dictation with some English. **Hold to speak, then release to transcribe and clean up the text locally before inserting it into the current field.**

This is an independent derivative of [Altboard](https://github.com/Altboard/Altboard). The current **0.1.0 developer preview** is intended for people who can build, sign and install the app themselves.

## What it does

- Local SenseVoice FP32 speech recognition and Qwen3.5 0.8B text cleanup.
- Hold to record and release to stop microphone capture; recognition and cleanup continue without recording.
- A keyboard and a separate on-device inference extension, without Picture in Picture or an idle recording session.
- Direct insertion of nonempty cleanup results; technical cleanup failures can fall back to the available transcript.
- One week of text-only history by default, with no retained recording files.
- A transparent Greek-key background and distinct recording, recognition, cleanup and completion states.
- Hold-to-repeat backspace, stopping on release or when moving off the key; a separate clear key remains available.

Developers prepare and import model files on the Mac. There is no in-app model download, recommendation catalog or manual rewrite menu.

## Status and limitations

This candidate derives from internal build41, used on an iPhone 15 Pro and iPad mini 7. Earlier device records confirm local recognition, 0.8B cleanup and insertion; hold-to-repeat backspace was also confirmed on the iPhone. Public configuration/build checks and trials on the maintainer's devices are recorded separately.

| Device samples | Release to insertion | Scope |
| --- | --- | --- |
| iPhone 15 Pro | 14.504 seconds | One first-load short utterance, including about 8.85 seconds to load the text model |
| iPad mini 7 | 16.155 / 3.734 seconds | Two short utterances; microphone capture stopped about 0.18 seconds after release |

These are **individual samples, not averages or long-term stability guarantees**. Initial loading can be noticeably slower. Long recordings, calls, locking, field changes, different editors, complete offline operation and broader mixed-language content still need testing. Device tests used iOS / iPadOS 27.2.1; the deployment target is not evidence that every older supported OS has been tested.

The initial default is the 0.8B cleanup model. The optional 2B model remains a research item without successful inference acceptance; on the iPhone, an existing memory preflight previously prevented loading and returned the original transcript.

## Build and install

You need a Mac, Xcode, your own Apple account and a real iPhone or iPad. Free Personal Team signing has worked on the maintainer's devices, but installations must be renewed under Apple's signing rules.

1. Follow the [build and installation guide](docs/en/build.md) and configure your own signing identity and identifiers.
2. Prepare and import weights using the [model guide](docs/en/models.md).
3. Build the main app, keyboard and inference extension together, add the keyboard in Settings and grant microphone access.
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

Changes include the Mandarin-oriented SenseVoice path, on-demand microphone capture and a separate inference extension, automatic cleanup delivery, one-week text-only history, and simplified keyboard appearance and controls.

## Feedback and contributions

Chinese and English reports are welcome in [this repository’s Issues](https://github.com/fullinbal-dot/yanxu-keyboard/issues), along with fixes and documentation improvements. Read [CONTRIBUTING.md](CONTRIBUTING.md) and include the version, device model, OS and reproduction steps. Do not submit personal recordings, full history, Apple credentials or signing materials.

[Changelog](CHANGELOG.md) · [Build guide](docs/en/build.md) · [Models](docs/en/models.md) · [Privacy and permissions](docs/en/privacy.md)

[验证记录 / Validation](docs/validation.md)
