# Model licenses and provenance / 模型许可与来源

The source-code GPL license does not cover pretrained weights. This repository provides local inference code and preparation instructions; it does not distribute the following model weights or a signed application containing them.

源码许可与模型许可分开。请保留模型名称、作者与来源信息；准备模型只在开发者的Mac上显式进行，App不恢复联网模型推荐/下载界面。

## Audio8-ASR-0.1B

- Audio8 model bundle and tokenizer: Edge0, [iOS model assets at revision `6a3f52c400cd436e1bd32c0514758345ddf14bfa`](https://huggingface.co/Edge0/Audio8-ASR-0.1B-iOS-ANE/tree/6a3f52c400cd436e1bd32c0514758345ddf14bfa/dist/ASRModels.bundle).
- Model terms: [upstream license at that revision](https://huggingface.co/Edge0/Audio8-ASR-0.1B-iOS-ANE/resolve/6a3f52c400cd436e1bd32c0514758345ddf14bfa/LICENSE), [Creative Commons Attribution-NonCommercial 4.0 International](https://creativecommons.org/licenses/by-nc/4.0/). The model and tokenizer are subject to attribution and noncommercial terms. The source release contains neither.
- The Audio8 SDK runtime source in `Packages/Audio8SpeechKit` comes from [historical revision `4b9f5164d917221dd28af4b858cd4feb02ca3607`](https://huggingface.co/Edge0/Audio8-ASR-0.1B-iOS-ANE/tree/4b9f5164d917221dd28af4b858cd4feb02ca3607/SpeechKit). Its [Apache-2.0 source license](../licenses/Audio8-SDK-Apache-2.0.txt) is separate from the model and tokenizer license.

开发者在 Mac 上显式准备 Audio8 模型。构建时 Xcode 将本地的 `Models/ASRModels.bundle` 放入推理扩展。请保留 Audio8 名称、作者及来源信息，并遵守模型的署名和非商业性使用条款。具体命令见[模型准备](zh-CN/models.md#1-构建前准备-audio8)。

## SenseVoiceSmall CoreML FP32

- Base model: [FunAudioLLM/SenseVoiceSmall](https://huggingface.co/FunAudioLLM/SenseVoiceSmall), by the FunASR / Alibaba Group authors.
- Conversion: [FluidInference/sensevoice-small-coreml](https://huggingface.co/FluidInference/sensevoice-small-coreml), fixed revision `74bdbe74b2258f25b5400db72f6cbfbef7c74ded`.
- Prepared files: FP32 preprocessor and encoder, vocabulary, upstream README and revision receipt. Runtime file hashes are recorded by the source model manifest / artifact definitions.
- The conversion README declares `license: other`, `license_name: sensevoice-upstream` and says the original model terms apply. Format conversion does not replace those terms with MIT.

The official base model card links to the [FunASR Model Open Source License Agreement](https://github.com/modelscope/FunASR/blob/main/MODEL_LICENSE), currently version 1.1. A verbatim [license snapshot](../licenses/FunASR-MODEL_LICENSE-v1.1.txt) is included from commit `58830eca4012644aac0c3218c3ccc7d98f003fda`, retrieved 2026-11-26. Its terms permit use/copy/modification/sharing subject to that agreement, require source/author attribution and model-name retention, and contain termination and revision provisions. This is separate from the MIT license of the SenseVoice program source.

That text snapshot fixes the document we inspected, **not** the historical license applicable to every older converted weight. The official card links to a moving branch. The conversion revision does not pin an exact original-model license version, and [upstream issue #3715](https://github.com/modelscope/FunASR/issues/3715) asks for clarification of that provenance. This project does not present the weights as MIT/Apache-2.0 or promise unrestricted redistribution. Obtain weights from their original provider and review the applicable model agreement. We retain the full text and original names rather than inventing substitute terms.

中文说明：当前保留的是官方协议全文和固定快照出处；不能因此断言旧转换权重的所有许可疑问均已解决。这里不重新分发权重，不把SenseVoice源码的MIT许可写成权重许可，也不把转换仓库标签当作新的授权。

## Qwen3.5 0.8B

- Base model: [Qwen/Qwen3.5-0.8B](https://huggingface.co/Qwen/Qwen3.5-0.8B), by the Qwen team, with [Apache License 2.0](https://huggingface.co/Qwen/Qwen3.5-0.8B/blob/main/LICENSE).
- A verbatim [Apache license text](../licenses/Qwen3.5-0.8B-LICENSE.txt) is retained. Its upstream URL and hash are recorded in [license sources](../licenses/sources.json).
- The verified local artifact is `qwen3.5-0.8b-q4_k_m.gguf`, 579,615,840 bytes, SHA256 `fb044e93939a70469c905781334f5de1e6c8b608ced6cbc8c9249bd4127d9526`.
- Existing quantized distribution source: `https://models.sayboard.app/llm/qwen35-0.8b-q4km.zip`. Archive SHA256 `9aff312bb24b9fc756f52c23b5472c48b0e38f5e8596491c6cad6602d9c63dab`. This is an upstream model distribution, not a Logos-hosted service or an independently identified new model author.

The checked archive contained the GGUF alone. The base model's Apache grant does not make a missing attribution notice unnecessary. Keep the Qwen model name, base-model source, conversion/distribution source and accompanying notices when preparing or redistributing an artifact. This repository neither bundles the GGUF nor claims to have reproduced the upstream quantization pipeline.

## Optional Qwen3.5 2B

The retained research artifact is `qwen3.5-2b-q5_k_m.gguf`, 1,568,476,256 bytes, SHA256 `3f50d5f830873c22d33558f69eb2c34aa59858f37e7a58a982aae88bb38ebe88`, from `https://models.sayboard.app/llm/qwen35-2b-q5km.zip`.

It is not the verified default: the iPhone 2B attempt was refused by the existing memory precheck and returned ASR text. Use the exact 2B base-model card/terms and artifact provenance for any separate preparation or distribution; the 0.8B license snapshot is not used as proof of a different artifact's terms. No 2B weights are included here.

## Other backends

WhisperKit, Moonshine and other upstream backend code remains in the source tree. Their models are not bundled by this project. Code-library notices do not grant rights to arbitrary model weights. Review the exact selected model card before obtaining other models.

## Source links

- [SenseVoice code / model distinction](https://github.com/FunAudioLLM/SenseVoice)
- [FunASR toolkit and model license distinction](https://github.com/modelscope/FunASR#license)
- [CoreML conversion at the fixed revision](https://huggingface.co/FluidInference/sensevoice-small-coreml/tree/74bdbe74b2258f25b5400db72f6cbfbef7c74ded)
- [License snapshot provenance](../licenses/sources.json)
