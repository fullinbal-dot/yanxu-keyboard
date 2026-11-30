# 变更记录 / Changelog

## v0.2.0-alpha.1 — 开发者预览 / Developer preview

应用版本 0.2.0（build 2），采用内部 build46 的识别路线与键盘布局，提供源码。

- Audio8 0.1B（CPU）为默认识别引擎，主 App 可手动切换到 SenseVoiceSmall FP32（CPU）。开发者在 Mac 上准备 Audio8 模型和 ONNX Runtime，模型按其独立的 CC BY-NC 4.0 条款使用。
- 自动整理可独立开关。非空整理结果直接输入，技术失败可回退已有转写。
- iPad 键盘内增加地球键，iPhone 使用系统地球键。两种布局的清空键在倒数第二行左侧，右侧退格支持长按连删。
- 公开 Release 构建保持 DEBUG 诊断日志关闭。公开配置和来源实机记录见[验证记录](docs/validation.md)。

### English

Source preview for app version 0.2.0 (build 2), adopting the speech path and keyboard layout from internal build 46.

- Audio8 0.1B (CPU) is the default speech engine. The main app allows manual switching to SenseVoiceSmall FP32 (CPU). Developers prepare the Audio8 model and ONNX Runtime on a Mac. The model has its own CC BY-NC 4.0 terms.
- Automatic cleanup has its own switch. Nonempty cleanup results are inserted, and a technical failure can fall back to the available transcript.
- iPad gets a globe key inside the keyboard. iPhone uses the system globe. In both layouts the clear key moves to the left of the second-to-last row, and backspace supports hold-to-repeat.
- Public Release builds keep the DEBUG diagnostic log disabled. See [validation](docs/validation.md) for public configuration checks and earlier device evidence.

## v0.1.0-alpha.1 — Developer preview / 开发者预览 — 2026-11-26

首个源码开发者预览，来源为自用内部build41。应用版本为0.1.0/build1；内部编号不作为公开语义版本。没有安装包或商店发行。

- 以中文和少量英文为重点，使用本机SenseVoice FP32识别与Qwen3.5 0.8B整理。
- 键盘按需采音、独立AU推理；松手停止采音，不使用小窗或空闲持续录音。
- 非空整理直接输入，技术失败可回退原文；无语义拒绝交付校验。
- 默认一周纯文字历史，不保留录音文件。
- 透明希腊回纹背景、统一状态圆钮、长按连删；去掉重复地球与设置齿轮，保留清空键。
- 提供中文/英文README、开发者配置模板、模型准备和签名安装说明。

已有基础实机记录来自iPhone15Pro和iPadmini7；iPhone长按退格已确认松手和移出停止。公开配置已通过独立目录无签名构建；真机签名、完整离线、其他系统、长录音与中断恢复仍分别验证，不因这个候选编号视为全部通过。

### English

First source-only developer preview, derived from internal build41. The app version is 0.1.0/build1; the internal build number is separate from the public semantic version. No installable package or store release is provided.

- Mandarin-focused local SenseVoice FP32 transcription and Qwen3.5 0.8B cleanup.
- On-demand keyboard capture with a separate AU inference extension; release stops capture, without a floating window or an idle recording session.
- Direct nonempty cleanup insertion and technical-failure fallback, without a semantic output veto.
- One-week text-only history by default; no retained recording files.
- Transparent Greek-key background, unified stateful microphone control and hold-to-repeat backspace; duplicate globe/settings controls removed, clear key retained.
- Chinese/English READMEs, developer configuration and model/signing/install guidance.

Earlier basic device evidence covers iPhone15Pro and iPadmini7; release/off-key stopping for repeated backspace was confirmed on the iPhone. The public configuration passed an unsigned build in an independent directory; device signing, complete offline behavior, other OS versions, long recordings and interruption recovery remain separate validation items.
