# Third-party notices / 第三方声明

Yanxu · Logos is a derivative of Altboard. The application source is distributed under **GNU GPL version 3 or, at your option, any later version**, preserving the upstream grant. See [LICENSE](LICENSE). Separate licenses and notices below continue to apply to their respective components; this file does not relicense them.

言序基于Altboard开发，保留上游许可、版权与来源。模型权重单独许可；本源码仓库不附带权重、个人签名包或预编译框架。

## Application baseline and reference implementation

| Component | Version / reference | Terms and scope |
| --- | --- | --- |
| [Altboard](https://github.com/Altboard/Altboard) | `f4e77949cb891f26cf234a0a074d78d14a3450dd` | Copyright (c) 2025 Altboard; GPL-3.0-or-later. Source and inherited resources retain their original notices. The upstream App Store listing is not a Logos distribution. |
| [KeyVox](https://github.com/macmixing/keyvox) | `44da3705fc3fc44b0c0213d4a819df77963e3757` | Source architecture/reference and adaptations for on-demand WebKit capture and Audio Unit communication. The MIT source-code notice is reproduced in [licenses/KeyVox-MIT.txt](licenses/KeyVox-MIT.txt). KeyVox's separately excluded brand imagery, logos, onboarding videos and product-specific adapters are not included under this reference. |

The concrete Logos changes are described in [docs/upstream-changes.md](docs/upstream-changes.md). Project-specific Greek-key visuals and Logos icon resources are distinct from KeyVox branding; this notice adds no separate proprietary asset exclusion to those new resources.

## Dependencies retained by the build

See [DependencyResolution.json](DependencyResolution.json), `project.yml` and the table below for pinned dependency versions. For tested engines, see the [validation record](docs/validation.md).

| Dependency | Version / source | Included notice |
| --- | --- | --- |
| Argmax OSS / WhisperKit | 1.1.0 | [MIT](licenses/Argmax-LICENSE.txt), plus [Argmax third-party NOTICES](licenses/Argmax-NOTICES.txt), including Apache-2.0 swift-transformers portions |
| DSWaveformImage | 14.3.0 | [MIT](licenses/DSWaveformImage-LICENSE.txt) |
| FluidAudio | 0.15.5 | [Apache-2.0](licenses/FluidAudio-LICENSE.txt), [fastcluster BSD-style notice](licenses/FluidAudio-fastcluster-LICENSE.txt), [VBx Apache-2.0 notice](licenses/FluidAudio-vbx-LICENSE.txt) |
| ZIPFoundation | 0.9.20 | [MIT](licenses/ZIPFoundation-LICENSE.txt) |
| swift-argument-parser | 1.8.2, resolved dependency | [Apache-2.0](licenses/swift-argument-parser-LICENSE.txt) |
| Audio8 SpeechKit | [Edge0 historical revision `4b9f5164d917221dd28af4b858cd4feb02ca3607`](https://huggingface.co/Edge0/Audio8-ASR-0.1B-iOS-ANE/tree/4b9f5164d917221dd28af4b858cd4feb02ca3607/SpeechKit) | [Apache-2.0](licenses/Audio8-SDK-Apache-2.0.txt) applies to the pinned SDK source in `Packages/Audio8SpeechKit`. See [source and manifest changes](Packages/Audio8SpeechKit/UPSTREAM.md). The model and tokenizer have separate terms. |
| Microsoft ONNX Runtime | [Microsoft.ML.OnnxRuntime 1.24.2](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2) | [MIT](licenses/ONNXRuntime-LICENSE.txt) and [third-party notices](licenses/ONNXRuntime-ThirdPartyNotices.txt). The developer prepares the official iOS runtime locally from the pinned NuGet archive. Yanxu’s [C/Swift compatibility adapter](Packages/onnxruntime-swift-package-manager/README.md) follows this repository’s GPL-3.0-or-later license. |
| llama.cpp / ggml | b10333 XCFramework source release | [MIT](licenses/llama.cpp-LICENSE.txt). The framework is fetched separately, not vendored in this repository. |
| Moonshine Swift package | 0.0.49 | The pinned wrapper checkout has no stand-alone LICENSE file. The publisher's current core license is retained as [Moonshine-LICENSE.txt](licenses/Moonshine-LICENSE.txt) for source/model context. It is not a release-specific audit of the 0.0.49 XCFramework or its embedded third-party code. The binary is obtained from its original release, not rehosted here. |

The Moonshine core publisher currently distinguishes MIT source and most current speech models from certain legacy non-English models and other separately licensed data. Logos uses Audio8 or SenseVoice for speech recognition and Qwen for cleanup. The project does not include Moonshine model weights. Do not assume the wrapper package or the app's GPL covers every downloadable model or binary constituent.

The notices above cover the inspected dependency license files and accompanying notices. A distributor of an executable must also preserve the notices supplied with the exact framework artifacts it redistributes; this source release does not claim an exhaustive binary-component audit.

## Model weights

Weights are **not** licensed by this repository's GPL grant and are **not** included in Git or releases. See [model licensing and provenance](docs/model-licenses.md) for the separate Audio8, SenseVoice and Qwen terms and snapshot sources. Developers prepare the Audio8 model and tokenizer under CC BY-NC 4.0 before building.

## Snapshot provenance

License text snapshots are kept verbatim. [licenses/sources.json](licenses/sources.json) records their official source URLs, resolved revisions where available, hashes and retrieval date. A retained snapshot records what was inspected; it does not create additional rights or freeze an upstream model agreement retroactively.
