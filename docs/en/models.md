# Prepare and import local models

[简体中文](../zh-CN/models.md) · [Home](../../README.en.md)

These are explicit developer commands on your Mac. The iOS app does not download models, and this repository does not include model weights. After import, dictation and text cleanup run on the device.

The default set contains:

| Model | Purpose | Prepared file size |
| --- | --- | --- |
| SenseVoiceSmall FP32 CoreML | Speech recognition, focused on Mandarin with some English, using the CPU route | 944,427,489 bytes, including provenance and a revision receipt |
| Qwen3.5 0.8B Q4_K_M GGUF | Automatic transcript cleanup | 579,615,840 bytes |

The prepared set is about 1.52GB. The current implementation keeps one copy for the main app's model UI and one for the independent inference extension, so allow about 3.05GB for model files on the device, plus system compilation caches and inference memory. Qwen 2B is optional and has not passed inference validation in this project; it is not the default.

[`models/manifest.json`](../../models/manifest.json) records exact files, sources, revisions and SHA256 hashes. Code and model weights have separate licenses; see [model licenses](../model-licenses.md) before obtaining or redistributing them.

## 1. Prepare on your Mac

Run these commands from the repository root using Python 3. No additional Python package is required.

If you already have the declared `ModelStaging` files, copy them offline:

```sh
python3 scripts/prepare-models.py --from /path/to/ModelStaging
```

The source should contain `Models/sensevoice-small-fp32/` and `LLMModels/qwen35-0.8b-q4km/`. A flat directory containing the two model-ID folders is also accepted. This mode does not use the network.

To explicitly download the files instead:

```sh
python3 scripts/prepare-models.py --download
```

Only `--download` requests model downloads. SenseVoice uses a pinned Hugging Face revision. Qwen uses the recorded upstream GGUF distribution archive and verifies its hash; this is not the model author's original Transformers format. An unavailable source or changed file produces an error rather than silently selecting another version. Obtain files according to your network access and applicable model terms.

Output goes to the local, Git-ignored `.models/` directory. To verify existing prepared files without copying or downloading:

```sh
python3 scripts/prepare-models.py --verify-only
```

Successful preparation proves that the files match the manifest. It does not prove successful inference on your device.

## 2. Install and open the main app once

Install all three targets using the [build guide](build.md). Keep the paired device unlocked and open Yanxu once to create its private and shared standard directories. Use the main app Bundle ID and App Group from your own local configuration, rather than someone else's identifiers.

Find your device ID:

```sh
xcrun devicectl list devices
```

Preview the copy commands without reading weights or contacting the device:

```sh
python3 scripts/import-models.py \
  --device YOUR_DEVICE_ID \
  --bundle-id YOUR_MAIN_APP_BUNDLE_ID \
  --app-group YOUR_APP_GROUP \
  --dry-run
```

Remove `--dry-run` to import:

```sh
python3 scripts/import-models.py \
  --device YOUR_DEVICE_ID \
  --bundle-id YOUR_MAIN_APP_BUNDLE_ID \
  --app-group YOUR_APP_GROUP
```

The script writes these model locations. It does not read history or audio, or clear unrelated destination files:

| Container | Directory |
| --- | --- |
| Main app private container | `Library/Application Support/Models/sensevoice-small-fp32/` |
| Main app private container | `Library/Application Support/LLMModels/qwen35-0.8b-q4km/` |
| Shared App Group | `Library/Application Support/StandaloneModels/sensevoice-small-fp32/` |
| Shared App Group | `Library/Application Support/StandaloneModels/qwen35-0.8b-q4km/` |

The private copies support the existing main-app model UI; the shared copies serve AU inference. Both are currently needed. Do not replace the shared standard Library path with a similarly named folder at the App Group root.

After each transfer, the script lists that model directory and verifies readable files and sizes, without copying the weights back to your Mac. Reopen the main app, select SenseVoice FP32 and Qwen 0.8B, enable automatic cleanup, then test dictation from the keyboard.

## 3. Optional 2B comparison

Only prepare and import this additional model if you want to investigate it:

```sh
python3 scripts/prepare-models.py --download --models qwen35-2b-q5km
python3 scripts/import-models.py \
  --device YOUR_DEVICE_ID --bundle-id YOUR_MAIN_APP_BUNDLE_ID \
  --app-group YOUR_APP_GROUP --models qwen35-2b-q5km
```

Use `--from` instead of downloading when you already have the files. Preparation and import do not change the app's selected model. 2B needs more storage and memory; the existing memory preflight rejected it in an iPhone test and returned the raw transcript. Text insertion alone does not establish that cleanup ran.

## Troubleshooting

- Hash failure: check the exact model, revision and directory layout. An FP16 or INT8 encoder is not a substitute for the declared FP32 file.
- Missing or inaccessible container: check installation of all three targets and a consistent App Group, then open the main app once on the unlocked device.
- The app lists models but keyboard inference fails: check the shared standard Library copy and AU host capabilities before downloading again.
- Slow first output: distinguish first-load time from later inputs. The few tested short utterances are not average-speed or stability guarantees.
