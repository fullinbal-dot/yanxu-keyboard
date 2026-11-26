# Validation / 验证记录

2026-11-26 · public configuration 0.1.0 build1 · developer preview.

## Public source candidate

- Xcode 27.2 / iPhoneOS 27.2 SDK: complete **unsigned** `Sayboard` scheme build succeeded in the independent candidate directory, including the keyboard and AU extension.
- Example configuration: `com.example.logos`, shared group `group.com.example.logos.shared`, no development team. Built Info.plist files for all three targets were checked against that configuration.
- Pinned Swift-package checkouts and the existing llama b10333 framework were reused locally. This was not a fresh-network-download or a new computer setup test.
- No public-configuration device signing or installation was performed. Earlier device evidence belongs to the separate self-use build described in the README.

## Existing automated checks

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
