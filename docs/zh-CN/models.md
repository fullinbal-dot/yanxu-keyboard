# 准备和导入本地模型

[English](../en/models.md) · [返回首页](../../README.md)

在 Mac 上准备模型，听写和整理都在设备上运行。iOS App 不下载模型，源码仓库不包含权重。

## 1. 构建前准备 Audio8

Audio8 0.1B（CPU）是默认语音识别引擎。准备模型前请查看其 [CC BY-NC 4.0 条款和来源](../model-licenses.md#audio8-asr-01b)。从仓库根目录选择一条命令执行。

```sh
python3 scripts/prepare-audio8.py --from /path/to/ASRModels.bundle
```

```sh
python3 scripts/prepare-audio8.py --download
```

第一条使用已有模型包，第二条在 Mac 上显式下载固定的上游版本。脚本按[模型清单](../../models/audio8-manifest.json)核对文件，结果写到 Git 忽略的 `Models/ASRModels.bundle`，约 437 MB。Xcode 构建时会把模型和分词文件装入本机推理扩展，使用 [构建教程](build.md) 安装即可。

## 2. 在 Mac 上准备 SenseVoice 和 Qwen

根据需要准备 SenseVoice 备用识别、Qwen 文字整理，或两者都准备。

| 模型 | 用途 | 已准备文件大小 |
| --- | --- | --- |
| SenseVoiceSmall FP32 CoreML | 中文为主、少量英文的语音识别，CPU 路线 | 944,427,489 字节，含来源说明与版本收据 |
| Qwen3.5 0.8B Q4_K_M GGUF | 自动整理识别文字 | 579,615,840 字节 |

如果两者都导入，Mac 上准备的文件约 1.52GB，设备中供设置界面和推理扩展使用的两份副本合计约 3.05GB。另留 Audio8 模型、系统编译缓存和推理内存余量。

具体文件、来源、固定版本和 SHA256 见 [`models/manifest.json`](../../models/manifest.json)。代码许可不等于模型权重许可；模型获取和再分发条款见[模型许可说明](../model-licenses.md)。

以下命令在仓库根目录执行，使用 Python 3，无需额外 Python 包。

已有符合清单的 `ModelStaging` 时，直接离线复制：

```sh
python3 scripts/prepare-models.py --from /path/to/ModelStaging
```

源目录应包含 `Models/sensevoice-small-fp32/` 和 `LLMModels/qwen35-0.8b-q4km/`。另一种可接受结构是在源目录下直接放这两个模型 ID 的文件夹。这个命令不会联网。

如果没有已有权重，可以明确运行下载模式：

```sh
python3 scripts/prepare-models.py --download
```

以上两条命令默认处理两个模型。如果只需要其中一个，可以加 `--models sensevoice-small-fp32` 或 `--models qwen35-0.8b-q4km`，导入时使用同一参数。只有 `--download` 会发起模型下载。SenseVoice 使用清单中的固定 Hugging Face revision；Qwen GGUF 使用清单记录的上游分发包并校验其哈希，不是模型作者的原始 Transformers 格式。来源不可用或内容改变时，脚本报错，不悄悄改用其他版本。请根据自身网络和模型许可条件获取文件。

准备结果放在本机 `.models/`，该目录不提交 Git。可单独核对已准备的文件：

```sh
python3 scripts/prepare-models.py --verify-only
```

准备脚本输出“成功”只证明文件符合清单，不代表模型已经在你的设备上推理通过。

## 3. 安装后导入 SenseVoice 和 Qwen

按照[构建教程](build.md)安装三个目标。保持设备已配对、解锁，在设备上打开一次言序，让主 App 创建私有和共享的标准目录。导入时使用你在本地配置中填写的主 App Bundle ID 和 App Group；不要照抄他人的个人标识。

查设备标识：

```sh
xcrun devicectl list devices
```

先预览复制命令（不读取权重、不连接设备）：

```sh
python3 scripts/import-models.py \
  --device YOUR_DEVICE_ID \
  --bundle-id YOUR_MAIN_APP_BUNDLE_ID \
  --app-group YOUR_APP_GROUP \
  --dry-run
```

去掉 `--dry-run` 正式导入：

```sh
python3 scripts/import-models.py \
  --device YOUR_DEVICE_ID \
  --bundle-id YOUR_MAIN_APP_BUNDLE_ID \
  --app-group YOUR_APP_GROUP
```

脚本复制到以下两个本机容器，不读取历史和录音，也不清空目的地其他文件：

| 容器 | 目录 |
| --- | --- |
| 主 App 私有容器 | `Library/Application Support/Models/sensevoice-small-fp32/` |
| 主 App 私有容器 | `Library/Application Support/LLMModels/qwen35-0.8b-q4km/` |
| 共享 App Group | `Library/Application Support/StandaloneModels/sensevoice-small-fp32/` |
| 共享 App Group | `Library/Application Support/StandaloneModels/qwen35-0.8b-q4km/` |

私有副本供主 App 的已有模型界面识别，共享副本供 AU 推理。当前两份都有用途；只导入其中一份会造成主 App 看不到模型或键盘找不到权重。不要改成 App Group 根目录的同名文件夹。

导入后脚本会读取上述模型目录的文件清单，核对可读性和尺寸；这不是把整个权重复制回 Mac。重新打开主 App，根据需要选择识别引擎。需要自动整理时，选用 Qwen3.5 0.8B 并打开“语音自动整理”。只需要识别时，可以关闭整理。切换识别引擎时，整理设置保持原样。

## 4. 可选 2B

只有明确需要对照研究时，才额外准备并导入它：

```sh
python3 scripts/prepare-models.py --download --models qwen35-2b-q5km
python3 scripts/import-models.py \
  --device YOUR_DEVICE_ID --bundle-id YOUR_MAIN_APP_BUNDLE_ID \
  --app-group YOUR_APP_GROUP --models qwen35-2b-q5km
```

已有权重也可用 `--from` 代替下载。准备或导入并不会切换 App 当前模型选择。2B 会增加磁盘和内存需求，当前 iPhone 测试曾被已有的内存预检查拒绝加载并回退识别原文；不要把“有文字”直接当作整理已完成。

## 常见问题

- Audio8 构建前找不到模型包时，先完成第 1 节，检查 `Models/ASRModels.bundle`。SenseVoice 校验失败时，核对清单指定的 FP32 模型、版本和目录结构。
- 容器不存在或无法访问：检查三个目标是否都已安装、App Group 是否与本地配置一致，并在解锁的设备上先打开主 App 一次。
- 主 App 有模型但键盘失败：核对共享 `Library/Application Support/StandaloneModels` 副本与 AU 宿主权限；不要重复下载来代替定位。
- 首次出字慢：记录首次模型加载与后续输入的区别。少数已测短句不是平均速度或完整稳定性保证。
