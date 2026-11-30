# Validation / 验证记录

## v0.2.0-alpha.1 · public configuration 0.2.0 build 2

### 公开构建 / Public build

- XcodeGen 已生成项目，公开配置的主 App、键盘和 AU 三目标通过 Release 无签名构建（`generic/platform=iOS`、`CODE_SIGNING_ALLOWED=NO`）。复用了已解析的固定依赖缓存，本次验证基于已有依赖环境。 / XcodeGen generated the project, and the main app, keyboard and AU extension passed the unsigned public Release build (`generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO`). This build reused the resolved pinned dependencies.
- 本地准备通过。脚本使用微软官方 ONNX Runtime 1.24.2 NuGet 归档，并核对和准备 Audio8 清单中的 20 个模型包文件。本轮未执行网络下载。 / Local preparation passed with Microsoft's official ONNX Runtime 1.24.2 NuGet archive and all 20 files in the pinned Audio8 model manifest. This check used existing local files.
- 设备记录来自自用 build46。此次公开配置没有在真机上签名、安装或试用。 / Internal build 46 provides earlier device evidence for the implementation. This public configuration was not signed, installed or tested on a device.

### 自动化检查 / Automated checks

| Command | Result |
| --- | --- |
| `bash Validation/test-dictation-core.sh` | 24 tests / 4 suites passed |
| `bash Validation/test-asr-core.sh` | 47 tests / 8 suites passed, including 4 Audio8 chunking tests with 7 parameterized cases |
| `bash Validation/test-text-history.sh` | 26 isolated assertions passed |
| `node Validation/test-keyboard-microphone-capture.mjs` | 13 production-script VM cases passed |
| `./scripts/lint-strings.sh` | No errors; one inherited Latvian translation marked `needs_review` |
| Audio8 preparation scripts `--help` | Both commands passed |
| Markdown local links and anchors | 96 checked |

## v0.1.0-alpha.1 · public configuration 0.1.0 build 1

2026-11-26 · developer preview.

### Public source candidate

- Xcode 27.2 / iPhoneOS 27.2 SDK: complete **unsigned** `Sayboard` scheme build succeeded in the independent candidate directory, including the keyboard and AU extension.
- Example configuration: `com.example.logos`, shared group `group.com.example.logos.shared`, no development team. Built Info.plist files for all three targets were checked against that configuration.
- Pinned Swift-package checkouts and the existing llama b10333 framework were reused locally. This was not a fresh-network-download or a new computer setup test.
- No public-configuration device signing or installation was performed. Earlier device evidence belongs to the separate self-use build described in the README.

### Automated checks

| Command | Result |
| --- | --- |
| `bash Validation/test-dictation-core.sh` | 24 tests / 4 suites passed |
| `bash Validation/test-asr-core.sh` | 43 tests / 7 suites passed |
| `bash Validation/test-text-history.sh` | 26 isolated assertions passed |
| `node Validation/test-keyboard-microphone-capture.mjs` | 13 production-script VM cases passed |
| `./scripts/lint-strings.sh` | No errors; one inherited Latvian translation marked `needs_review` |
| Python script syntax and `--help` | Passed |
| Markdown local links | No missing targets |

Model-manifest hashes for the existing SenseVoice files and Qwen0.8B GGUF were verified locally without downloading weights. Model import was checked using command previews and an existing file-inventory fixture; it was not executed against a device for this release. The import script's JSON readback uses an explicit temporary file, including nested model paths.

A first candidate build caught an added `zh-Hans` locale that did not have all required app-name translations. It was corrected to the inherited `zh` locale, and the full build then passed. The original string-catalog check was kept.

中文说明：公开配置已在独立目录完整编译，自动化检查如上。没有把无签名构建、模拟采音或模型文件校验当作公开配置的真机成功；使用者仍需用自己的签名、设备和示例语句验证。
