# 参与贡献 / Contributing

中文和英文反馈、修复及文档改进都欢迎。这个开发者预览面向自行编译者，维护范围与已知限制见[中文首页](README.md)和[English README](README.en.md)。

## 报告问题

在本仓库的 Issues 中提供：

- 应用版本或源码提交、设备型号、iOS/iPadOS版本。
- 复现步骤、预期行为与实际结果。
- 问题发生在采音、识别、整理、插入还是历史保存；如果不确定，直接描述看到的表现。
- 自愿提供的相关错误片段；不要求完整日志或口述正文。

不要上传Apple账号/密码、私钥、证书、描述文件、个人设备标识、私人录音或完整历史。涉及原始语音时，优先提供你专门编写和录制的非私人示例。

## 提交改动

1. 从当前源码建立分支，保持改动聚焦。
2. 为行为修复提供合适的验证：记录设备、系统、步骤和结果；编译成功与真机可用分别说明。
3. 涉及权限、数据保留、联网、交互或结果交付策略的较大改动，先在Issue中说明具体影响。不要把“保护原意”自行变成阻断输出。
4. 维护中文和英文README中的功能、限制与构建说明一致；依赖、模型或许可变更同步更新对应文档。
5. 保留上游版权和许可，并为实际引入的第三方代码/素材补齐来源。请只提交你有权贡献的内容。

模型、个人签名配置、构建缓存与设备数据不属于源码贡献。不要为了让测试通过而把个人路径或账号写进工程。

## English

Reports, fixes and documentation improvements in Chinese or English are welcome. This preview targets people who build it themselves; see the [English README](README.en.md) for scope and limitations.

For issues, include the app version or commit, device model, OS, reproduction steps, expected behavior and actual result. Describe whether capture, recognition, cleanup, insertion or history failed, if known. Relevant error excerpts are optional; full logs and dictated text are not required.

Do not upload Apple credentials, private keys, certificates, provisioning profiles, personal device identifiers, private recordings or full history. Prefer a new nonprivate sample when audio is needed.

Keep changes focused and report appropriate validation. Distinguish successful compilation from on-device behavior. Discuss substantial changes to permissions, networking, data retention, interaction or output delivery before implementation; preserving meaning is not permission to block output. Keep both READMEs and affected dependency/model/license documents consistent. Retain upstream notices and contribute only material you have the right to share.

Model weights, personal signing configuration, build caches and device data do not belong in source contributions.
