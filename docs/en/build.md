# Build, install and renew signing

[English home](../../README.en.md) · [简体中文](../zh-CN/build.md) · [Model preparation](models.md)

This guide is for the self-built developer preview. The main app, keyboard and local inference extension are three targets and must be built and installed together. Initial setup downloads developer tools, dependencies and models; the current dictation pipeline runs on the device after model import.

## 1. Environment

- A Mac that can run Xcode. The maintainer's builds used Xcode 27.2. The deployment target is iOS 17.0, while device trials used iOS / iPadOS 27.2.1.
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

Prepare the local llama.cpp framework:

```sh
./scripts/bootstrap-llama.sh
```

This downloads a development dependency on the Mac. It does not enable model downloads inside the iOS app. Other Swift packages are resolved from pinned declarations in the project. Keep `DependencyResolution.json` as a version record rather than upgrading packages indiscriminately to bypass a failure.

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

## 5. Import models

After installation, unlock the device and open the main app once to initialize its containers. Follow the [model guide](models.md) on your Mac to prepare and import the pinned SenseVoice and Qwen0.8B files. Existing weights can be prepared with `python3 scripts/prepare-models.py --from /path/to/ModelStaging`; otherwise you may explicitly run `python3 scripts/prepare-models.py --download`. Import uses `scripts/import-models.py` with your own device, application identifier and shared group; the model guide contains the full command. Reopen the main app afterward and select SenseVoice FP32 and Qwen0.8B. Both the location used by the settings UI and the shared location used by the AU must be prepared correctly. Copying files to an arbitrary directory is not evidence that inference works.

Do not uninstall the app as a first response to expiring signing; uninstalling may remove models, settings and history.

## 6. Permissions and first input

1. Add “Logos/言序” under Settings → General → Keyboard → Keyboards → Add New Keyboard.
2. Enable Allow Full Access for that keyboard. The current implementation uses shared storage and extension communication; the permission itself is not evidence of an upload.
3. Open the main app's setup screen and select the microphone item to request and grant system permission. If previously denied, use the app's system permission settings to enable it.
4. In a normal editable field, switch to Logos using the system globe key.
5. Hold the central button, say a short sample sentence written for testing, release and wait for recognition, cleanup and insertion.
6. Check that microphone use stops after release. The main app's history should contain text with no recording player.

The keyboard has no separate settings cog or duplicate globe. Use the system globe to change keyboards. The trash key clears text; backspace supports a single tap or hold-to-repeat. Open the main app for its settings and history.

The main app, keyboard and inference extension all run on the same iPhone/iPad. The main app is not a cloud service, and the Mac is not the dictation inference server.

## 7. Diagnose a problem

The keyboard uses the central button's states for recording and processing, without preparation or error banners. Development builds expose local technical records under the main app's settings. Release builds do not write the DEBUG diagnostic log.

Reports should include app version, device model, OS, reproduction steps and the failing stage. Do not provide Apple passwords, signing files, private recordings or full history. Extract only relevant errors you are comfortable making public.

File availability, signing, AU communication, recognition, cleanup and final insertion are separate stages. Receiving the fallback transcript does not prove that cleanup inference succeeded.

## 8. Renew free signing

Free Personal Team installations need periodic renewal. Use the actual expiry of the profile issued by Xcode; the maintainer's profiles lasted approximately seven days. A date from someone else's installation is not your expiry date.

Rebuild and overwrite-install all three targets using your same team, identifiers and App Group. Keep the app, models and history rather than uninstalling first. Renewal requires a working Mac/Xcode setup and account; the project provides no signing service or automatic computer-free renewal.

References: [Apple developer account and free-team limits](https://developer.apple.com/help/account/basics/about-your-developer-account/), [enabling Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device).
