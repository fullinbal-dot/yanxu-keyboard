# Build, install and renew signing

[English home](../../README.en.md) · [简体中文](../zh-CN/build.md) · [Model preparation](models.md)

This guide is for the self-built developer preview. The main app, keyboard and local inference extension are three targets and must be built and installed together. Initial setup requires developer tools, runtimes and models. Prepare the Audio8 model before building so it installs with the local inference extension. Import SenseVoice and Qwen after installation as needed. Dictation runs on the device.

## 1. Environment

- A Mac that can run Xcode. The maintainer's builds used Xcode 27.2. The deployment target is iOS / iPadOS 18.0. Earlier device trials of the source build used iOS / iPadOS 27.2.1.
- Your own Apple account. A free Personal Team can be used initially, with expiring development signing that must be renewed.
- An unlocked real iPhone or iPad, a cable and sufficient storage for the models. A simulator build does not validate keyboard microphone access or AU behavior on a device.
- Xcode Command Line Tools and XcodeGen. Homebrew users can install `xcodegen`; obtain and open Xcode through Apple's channels to complete its required setup.

Check the tools in Terminal:

```sh
xcodebuild -version
xcodegen --version
```

If `xcodebuild` points only to Command Line Tools, select the intended installation in Xcode → Settings → Locations. There is no need to broadly change keychain permissions for this project.

## 2. Source and pinned dependencies

Clone the repository or download the source and enter the directory containing `project.yml`. XcodeGen generates the project; personal `.xcodeproj` user state is not published.

```sh
git clone https://github.com/fullinbal-dot/yanxu-keyboard.git
cd yanxu-keyboard
```

Prepare llama.cpp and Microsoft ONNX Runtime 1.24.2, which Audio8 uses. The second command fetches the pinned official NuGet archive. If you already have it locally, pass `--from /path/to/microsoft.ml.onnxruntime.1.24.2.nupkg`.

```sh
./scripts/bootstrap-llama.sh
python3 scripts/bootstrap-audio8-runtime.py
```

Before generating the project, follow the [model guide](models.md) to prepare `Models/ASRModels.bundle`. You can copy an existing model bundle or explicitly download the pinned upstream model on the Mac.

The project resolves other Swift packages from pinned declarations. See `DependencyResolution.json` for the version record.

## 3. Your configuration

Generate local configuration using your reverse-domain application identifier and 10-character Team ID:

```sh
./scripts/configure.sh --bundle-id com.yourname.logos --team YOUR_TEAM_ID
```

Replace both placeholder values; `YOUR_TEAM_ID` is not a usable account. The script only generates an ignored `Config/Local.xcconfig`; the next XcodeGen command generates the Xcode project. See `Config/Local.xcconfig.example` for the configuration format.

Do not commit `Config/Local.xcconfig`.

| Setting | Purpose |
| --- | --- |
| `DEVELOPMENT_TEAM` | Your development team from the account signed into Xcode |
| `LOGOS_BUNDLE_ID_BASE` | Your own base application identifier |
| `LOGOS_APP_GROUP` | The App Group shared by all three targets; defaults to `group.<bundle-id>.shared` |
| `LOGOS_URL_SCHEME` | Main-app deep-link identifier; defaults to the base Bundle ID |

These values must agree across the app, keyboard, inference extension, signed capabilities and runtime shared-container access. Changing one target in Xcode is insufficient. Do not reuse someone else's Team or signing materials.

Generate the project separately, then open it:

```sh
xcodegen generate
open Sayboard.xcodeproj
```

For a compilation-only check, use `./scripts/configure.sh --bundle-id com.example.logos --unsigned`, then run `xcodegen generate` and set `CODE_SIGNING_ALLOWED=NO` in the build command. This mode replaces the local configuration with unsigned settings. Before device installation, rerun configuration with your own `--bundle-id` and `--team`, then regenerate the project. An unsigned build cannot be installed for use and does not validate shared storage or microphone access on a device.

## 4. Device and signing

1. Sign in to your Apple account in Xcode → Settings → Accounts. Enter passwords, two-factor codes and keychain confirmations yourself.
2. Connect the device by cable, unlock it and accept the system trust prompt.
3. Enable Developer Mode when required; if the device restarts, confirm activation afterward.
4. Choose the `Sayboard` scheme and your real device. All three targets use the same team, distinct Bundle IDs and the same App Group.
5. Keep `inter-app-audio` on the main app and keyboard: those hosts need it to discover and access the local AU inference extension. The inference extension uses the shared group; do not copy every host capability onto it.
6. Build and install. If asked, trust your developer app under Settings → General → VPN & Device Management.

This is the project's current AU hosting approach, not an App Store review result or a guarantee about future systems. On failure, inspect the actual signing and target configuration before assuming free accounts cannot support the setup. Repeated restarts or reinstalls are not a general fix.

## 5. Choose a speech engine and cleanup settings

Audio8 is the default speech engine and installs with the inference extension. For SenseVoice fallback recognition or Qwen text cleanup, open the main app once on the unlocked device, then follow the [model guide](models.md) to prepare and import the weights you need. After import, switch speech engines on the Models tab under Speech Recognition (语音识别). For automatic cleanup, select Qwen3.5 0.8B and enable the automatic cleanup setting (语音自动整理). The speech engine and cleanup setting are independent.

Do not uninstall the app as a first response to expiring signing; uninstalling may remove models, settings and history.

## 6. Permissions and first input

1. Add “Logos/言序” under Settings → General → Keyboard → Keyboards → Add New Keyboard.
2. Enable Allow Full Access for that keyboard. The current implementation uses shared storage and extension communication; the permission itself is not evidence of an upload.
3. Open the main app's setup screen and select the microphone item to request and grant system permission. If previously denied, use the app's system permission settings to enable it.
4. Use your current keyboard’s globe key to switch to Logos in a regular text field. From Logos, use the system globe on iPhone. On iPad, tap the globe in Logos to switch keyboards or hold it to open the system keyboard list.
5. Hold the central button, say a short test sentence, then release and wait for the text to appear. If automatic cleanup is enabled, it runs after recognition.
6. Check that microphone use stops after release. The main app's history should contain text with no recording player.

In both regular and symbol layouts, the clear key is on the left of the second-to-last row. The backspace key on the right supports a single tap or hold-to-repeat. Open the main app for settings and history.

Logos declares its own voice input through `hasDictationKey`. On some devices, iOS still displays its Globe and Dictation controls below the keyboard and controls their visibility. [Apple virtual keyboard guidelines](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards) · [Configure a custom keyboard](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface)

The main app, keyboard and inference extension all run on the same iPhone/iPad. The main app is not a cloud service, and the Mac is not the dictation inference server.

## 7. Diagnose a problem

The keyboard uses the central button's states for recording and processing, without preparation or error banners. Development builds expose local technical records under the main app's settings. Release builds do not write the DEBUG diagnostic log.

Reports should include app version, device model, OS, reproduction steps and the failing stage. Do not provide Apple passwords, signing files, private recordings or full history. Extract only relevant errors you are comfortable making public.

File availability, signing, AU communication, recognition, cleanup and final insertion are separate stages. Receiving the fallback transcript does not prove that cleanup inference succeeded.

## 8. Renew free signing

Free Personal Team provisioning profiles expire seven days after issuance. Check the actual expiry on the profile Xcode issues for your installation.

Rebuild and install over the existing app using the same team, Bundle IDs and App Group so you keep the existing models, settings and history. After initial pairing, you can update wirelessly when your Mac and device are on the same IPv6-enabled Wi‑Fi network and Xcode can connect. Renewal requires a working Mac, Xcode and account. This project provides no signing or automatic renewal service.

[Apple developer account and free-team limits](https://developer.apple.com/help/account/basics/about-your-developer-account/) · [Xcode wireless device help](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub) · [Enable Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
