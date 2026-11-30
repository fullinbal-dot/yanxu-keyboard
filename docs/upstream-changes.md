# Upstream source and changes / 上游来源与改动

Yanxu · Logos is an independently maintained derivative of [Altboard](https://github.com/Altboard/Altboard), not an official Altboard or KeyVox release. The baseline is commit [`f4e77949cb891f26cf234a0a074d78d14a3450dd`](https://github.com/Altboard/Altboard/commit/f4e77949cb891f26cf234a0a074d78d14a3450dd). The application retains its GPL-3.0-or-later grant and notices.

The first source preview derived from internal build 41. The 0.2.0 preview adopts the Audio8 route and keyboard layout from internal build 46. Developers configure their own identifiers and signing. Original module and type names such as `Sayboard` remain.

## Material changes to the baseline

- A press-and-hold dictation flow focused on Mandarin and some English; release stops capture, followed by local recognition, text cleanup and insertion.
- A local WebKit capture page inside the keyboard and an out-of-process Audio Unit extension for inference. The active keyboard path does not use the previous continuously held recording session or PiP. The architecture was informed by KeyVox's MIT source at [`44da3705fc3fc44b0c0213d4a819df77963e3757`](https://github.com/macmixing/keyvox/tree/44da3705fc3fc44b0c0213d4a819df77963e3757).
- Audio8 0.1B CPU inference by default and SenseVoiceSmall CoreML FP32 CPU inference as a manually selected fallback. Optional local Qwen3.5 0.8B text cleanup runs through llama.cpp.
- The developer prepares Audio8 before building and imports SenseVoice or Qwen on the Mac when needed. The app has no online model catalog, recommendation or download interface.
- Text delivery accepts a nonempty cleanup result. Technical cleanup failure can return existing ASR text; there is no semantic-fidelity veto. Cancellation and document/request association remain separate from failure fallback.
- Default one-week text-only history. No new dictation audio file is retained. Existing old-format history decoding is kept for compatibility.
- A Greek-inspired icon, transparent vector meander linework and a five-state central microphone control. The original app-name/store marketing is not presented as this project's own distribution.
- The keyboard has no reminder banners, manual polish menu or settings shortcut. iPad has a bottom-row globe key, while iPhone uses the system globe. The clear key is on the left of the second-to-last row in regular and symbol layouts. Backspace uses the system long-press repeat behavior. [Apple virtual keyboard guidelines](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards)
- Project identifiers/signing are configurable for self-build users; all three targets and runtime shared-group access must be kept in agreement.

## Evidence scope

The initial local flow was exercised on an iPhone 15 Pro and iPad mini 7; this is not a complete compatibility matrix. The backspace repeat/release/slide-out behavior was separately confirmed on iPhone. See the [validation record](validation.md) for the scope of the public build checks and device testing.

Some baseline backend and session code remains for compatibility and future maintenance; remaining source is not a promise that every historical feature is part of the currently tested path. See the README, build guide and model preparation guide for the current setup.

## Attribution

- Altboard authors: application baseline, source structure and inherited components/resources under the retained license.
- KeyVox authors, including Dominic Esposito: MIT source references/adaptations for capture and AU communication; [source notice](../licenses/KeyVox-MIT.txt). KeyVox's excluded proprietary visual/model assets are not granted by MIT and are not imported through this reference.
- Edge0 for Audio8, Microsoft for ONNX Runtime, FluidInference / FluidAudio, the FunASR / SenseVoice authors, Qwen authors, llama.cpp/ggml authors and the dependencies listed in [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md).

This change summary records provenance and modifications. It does not replace the original copyright notices or independently relicense third-party model weights.
