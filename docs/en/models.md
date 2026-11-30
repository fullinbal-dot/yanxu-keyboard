# Prepare and import local models

[简体中文](../zh-CN/models.md) · [Home](../../README.en.md)

Prepare the models on your Mac. Dictation and text cleanup run on the device. The iOS app does not download models, and this source repository contains no weights.

## 1. Prepare Audio8 before building

Audio8 0.1B (CPU) is the default speech engine. Review the [CC BY-NC 4.0 terms and provenance](../model-licenses.md#audio8-asr-01b), then run one of these commands from the repository root.

```sh
python3 scripts/prepare-audio8.py --from /path/to/ASRModels.bundle
```

```sh
python3 scripts/prepare-audio8.py --download
```

The first command uses an existing bundle. The second explicitly downloads the pinned upstream model on your Mac. Both verify the files against the [model manifest](../../models/audio8-manifest.json) and prepare the Git-ignored `Models/ASRModels.bundle` directory, which takes about 437 MB. Xcode embeds the model and tokenizer in the local inference extension when you follow the [build guide](build.md).

## 2. Prepare SenseVoice and Qwen on your Mac

Prepare SenseVoice for fallback recognition, Qwen for automatic text cleanup, or both. No additional Python packages are required.

| Model | Purpose | Prepared file size |
| --- | --- | --- |
| SenseVoiceSmall FP32 CoreML | Speech recognition, focused on Mandarin with some English, using the CPU route | 944,427,489 bytes, including provenance and a revision receipt |
| Qwen3.5 0.8B Q4_K_M GGUF | Automatic transcript cleanup | 579,615,840 bytes |

If you import both models, allow about 1.52 GB for prepared files on the Mac and 3.05 GB on the device for the copies used by the main app and inference extension. Also allow space for the Audio8 model, system compilation caches and inference memory.

[`models/manifest.json`](../../models/manifest.json) records exact files, sources, revisions and SHA256 hashes. Code and model weights have separate licenses; see [model licenses](../model-licenses.md) before obtaining or redistributing them.

Run these commands from the repository root using Python 3.

If you already have the declared `ModelStaging` files, copy them offline:

```sh
python3 scripts/prepare-models.py --from /path/to/ModelStaging
```

The source should contain `Models/sensevoice-small-fp32/` and `LLMModels/qwen35-0.8b-q4km/`. A flat directory containing the two model-ID folders is also accepted. This mode does not use the network.

To explicitly download the files instead:

```sh
python3 scripts/prepare-models.py --download
```

These commands prepare both models by default. To prepare just one, add `--models sensevoice-small-fp32` or `--models qwen35-0.8b-q4km`, then pass the same option to the import command. Only `--download` requests model downloads. SenseVoice uses a pinned Hugging Face revision. Qwen uses the recorded upstream GGUF distribution archive and verifies its hash; this is not the model author's original Transformers format. An unavailable source or changed file produces an error rather than silently selecting another version. Obtain files according to your network access and applicable model terms.

Output goes to the local, Git-ignored `.models/` directory. To verify existing prepared files without copying or downloading:

```sh
python3 scripts/prepare-models.py --verify-only
```

Successful preparation proves that the files match the manifest. It does not prove successful inference on your device.

## 3. Import SenseVoice and Qwen after installation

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

After each transfer, the script lists that model directory and verifies readable files and sizes, without copying the weights back to your Mac. Reopen the main app and select the speech engine you want. For automatic text cleanup, select Qwen3.5 0.8B and enable the cleanup setting. Turn it off for transcription only. Switching speech engines keeps the cleanup setting as it is.

## 4. Optional 2B comparison

Only prepare and import this additional model if you want to investigate it:

```sh
python3 scripts/prepare-models.py --download --models qwen35-2b-q5km
python3 scripts/import-models.py \
  --device YOUR_DEVICE_ID --bundle-id YOUR_MAIN_APP_BUNDLE_ID \
  --app-group YOUR_APP_GROUP --models qwen35-2b-q5km
```

Use `--from` instead of downloading when you already have the files. Preparation and import do not change the app's selected model. 2B needs more storage and memory; the existing memory preflight rejected it in an iPhone test and returned the raw transcript. Text insertion alone does not establish that cleanup ran.

## Troubleshooting

- If the build cannot find Audio8, complete step 1 and check `Models/ASRModels.bundle`. For a SenseVoice verification failure, check the exact FP32 model, revision and directory layout in its manifest.
- Missing or inaccessible container: check installation of all three targets and a consistent App Group, then open the main app once on the unlocked device.
- The app lists models but keyboard inference fails: check the shared standard Library copy and AU host capabilities before downloading again.
- Slow first output: distinguish first-load time from later inputs. The few tested short utterances are not average-speed or stability guarantees.
