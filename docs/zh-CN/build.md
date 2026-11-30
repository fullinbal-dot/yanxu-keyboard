# 构建、安装与续签

[中文首页](../../README.md) · [English](../en/build.md) · [模型准备](models.md)

本教程用于自行编译的开发者预览版。主 App、键盘和本机推理扩展是三个目标，必须一并构建安装。首次准备需要开发工具、运行库和模型。Audio8 模型在构建前准备，随本机推理扩展安装。SenseVoice 和 Qwen 可以在安装后导入。听写在设备本机执行。

## 1. 准备环境

- 一台可运行 Xcode 的 Mac。自用版本已使用 Xcode 27.2 构建；工程的最低部署设置为 iOS / iPadOS 18.0，来源版本的实机验证使用 iOS / iPadOS 27.2.1。
- 自己的 Apple 账号。可以先使用免费的 Personal Team；开发签名存在有效期，需要续签。
- 已解锁的真实 iPhone 或 iPad、数据线，以及足够的模型存储空间。模拟器构建不能代替键盘麦克风和 AU 真机试用。
- Xcode Command Line Tools 与 XcodeGen。Homebrew 使用者可安装 `xcodegen`；Xcode 本体通过 Apple 提供的渠道安装并首次打开，完成需要的组件安装。

在终端确认工具：

```sh
xcodebuild -version
xcodegen --version
```

如果 `xcodebuild` 仅指向 Command Line Tools，请在 Xcode 的 Settings → Locations 中选择正确的 Command Line Tools。无需为了本项目批量修改钥匙串权限。

## 2. 获取源码与固定依赖

克隆仓库或下载源码，进入包含 `project.yml` 的目录。工程通过 XcodeGen 生成，不直接提交个人 `.xcodeproj` 用户状态。

```sh
git clone https://github.com/fullinbal-dot/yanxu-keyboard.git
cd yanxu-keyboard
```

准备 llama.cpp 和 Audio8 使用的微软 ONNX Runtime 1.24.2。第二条命令获取固定版本的官方 NuGet 归档。有本地归档时可用 `--from /path/to/microsoft.ml.onnxruntime.1.24.2.nupkg`。

```sh
./scripts/bootstrap-llama.sh
python3 scripts/bootstrap-audio8-runtime.py
```

在生成工程前，按[模型说明](models.md)准备 `Models/ASRModels.bundle`。可从已有的合规模型包复制，也可在 Mac 上显式下载官方固定版本。

其他 Swift 依赖由工程中的固定版本声明解析，版本记录见 `DependencyResolution.json`。

## 3. 填写自己的配置

使用自己的反向域名应用标识和10位Team ID生成本机配置：

```sh
./scripts/configure.sh --bundle-id com.yourname.logos --team YOUR_TEAM_ID
```

请把两个占位值替换成自己的值；`YOUR_TEAM_ID`不是可用账号。脚本只生成不提交的 `Config/Local.xcconfig`；Xcode工程由下一步的XcodeGen命令生成。需要手动查看配置格式时，参考 `Config/Local.xcconfig.example`。

`Config/Local.xcconfig` 不应提交。配置要点：

| 配置 | 用途 |
| --- | --- |
| `DEVELOPMENT_TEAM` | 你在 Xcode 中登录的开发团队 |
| `LOGOS_BUNDLE_ID_BASE` | 你自己的应用标识前缀 |
| `LOGOS_APP_GROUP` | 三个目标共同使用的 App Group，默认 `group.<应用标识>.shared` |
| `LOGOS_URL_SCHEME` | 主 App深链标识，默认使用应用标识 |

这些值需要在主 App、键盘、推理扩展、签名能力和运行时共享容器中保持一致。不要只在 Xcode 界面替换一个目标的标识，也不要沿用其他人的 Team 或签名材料。

完成配置后，单独生成工程再打开：

```sh
xcodegen generate
open Sayboard.xcodeproj
```

仅核对编译时可以使用 `./scripts/configure.sh --bundle-id com.example.logos --unsigned`，再执行 `xcodegen generate` 并在构建命令中设置 `CODE_SIGNING_ALLOWED=NO`。这个模式会把本机配置设为无签名；准备安装到设备前，请重新用自己的 `--bundle-id` 与 `--team` 运行配置脚本并重新生成工程。无签名构建不能安装使用，也不能替代共享容器与麦克风的真机验证。

## 4. 设备与签名

1. 在 Xcode → Settings → Accounts 登录你自己的 Apple 账号；密码、双重认证与系统钥匙串提示由你本人完成。
2. 数据线连接设备，解锁并按系统提示信任这台 Mac。
3. 按系统要求启用开发者模式；若要求重启，重启后再次确认启用。
4. 在 Xcode 选择 `Sayboard` scheme 和自己的真实设备，确认三个目标使用同一团队、各自唯一的 Bundle ID 与同一 App Group。
5. 主 App 和键盘保留 `inter-app-audio` 能力；它用于发现和访问本机 AU 推理扩展。推理扩展本身使用共享组，不需要把宿主权限复制给所有目标。
6. 运行构建安装。首次安装若系统要求信任开发者 App，在设备“设置 → 通用 → VPN 与设备管理”按提示完成。

这是本项目当前的 AU 宿主访问方式，不代表商店审核结论或未来系统兼容性保证。失败时先检查实际签名和目标配置，不先假定免费账号一定不支持，也不要反复重启或重装作为通用修复。

## 5. 选择识别引擎与整理

Audio8 默认用于识别，模型随推理扩展安装。若需要 SenseVoice 备用识别或 Qwen 文字整理，先在已解锁的设备上打开主 App 一次，再按[模型说明](models.md)准备并导入所需权重。导入完成后，打开主 App 的“本地模型”，在“语音识别”中切换引擎。需要文字整理时，选用 Qwen3.5 0.8B 并开启“语音自动整理”。识别引擎与整理开关可分别设置。

不要先卸载应用来解决续签问题；卸载可能同时移除模型、设置和历史。

## 6. 授权与第一次输入

1. 在设备“设置 → 通用 → 键盘 → 键盘 → 添加新键盘”中添加“言序/Logos”。
2. 打开该键盘的“允许完全访问”。它用于当前共享容器和扩展通信；这个系统权限本身不等于已经上传数据。
3. 打开言序主 App 的初始设置，点麦克风项触发系统请求并允许。若先前拒绝，按系统设置中该 App 的权限入口重新允许。
4. 在普通可编辑输入框中，通过当前键盘的地球键切换到言序。使用言序时，iPhone 继续用系统地球键切换，iPad 可点按言序底行的地球键切换，也可长按它打开系统键盘列表。
5. 按住中间圆钮说一句测试短句，松手等待文字填入。如果开启了自动整理，识别后会先整理文字。
6. 松手后观察麦克风指示是否关闭；在主 App 历史页确认只有文字，没有录音播放器。

普通和符号布局都把清空键放在倒数第二行左侧。右侧退格可点按删除一个字符或长按连删。设置和历史在主 App 中。

言序通过 `hasDictationKey` 声明自带语音输入。一些设备仍会在键盘外侧显示系统地球和听写按钮，由系统决定。 [Apple 虚拟键盘设计指南](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards) · [配置自定义键盘](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface)

主 App、键盘和推理扩展都运行在当前手机/iPad上；主 App不是云端服务，Mac也不是听写推理服务器。

## 7. 查看问题

当前键盘用圆钮状态表示录音与处理，不显示准备/失败提醒文字。开发构建可在主 App“设置 → 运行记录”查看本机技术信息；Release 构建不会写入 DEBUG 诊断日志。

反馈时给出应用版本、设备型号、系统版本、复现步骤和相关错误阶段。不要提供 Apple 密码、签名文件、私人录音或完整历史。只提取你愿意公开的必要错误信息。

常见区别：模型文件齐全、签名成功、AU 通道可用、识别成功、整理成功和最终插入是不同阶段。技术失败回退原文不代表整理模型已经成功运行。

## 8. 免费签名续签

免费 Personal Team 的设备描述文件从签发日起 7 天到期。具体时间以 Xcode 签发的描述文件为准。

用同一开发团队、应用标识和 App Group 重新构建并覆盖安装三个目标，可继续使用现有模型、设置与历史。初次与 Xcode 配对后，Mac 与设备连接到同一启用 IPv6 的 Wi‑Fi 网络，并且 Xcode 能连接设备时，即可无线更新。项目的续签需要 Mac、Xcode 和有效账号，没有代签或自动续签服务。

[Apple 免费账号及有效期说明](https://developer.apple.com/help/account/basics/about-your-developer-account/) · [Xcode 无线连接说明](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub) · [启用开发者模式](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
