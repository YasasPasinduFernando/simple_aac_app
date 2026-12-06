# Performance & Memory Report — Simple AAC v2.0.0

## 1. Build Mode & Manifest Audit
- **DEV APK (`SimpleAAC-v2.0.0-Final-DEV.apk`):**
  - Verified via `aapt2 dump xmltree` + `unzip -l`:
    - `package="lk.yasas.simpleaac.dev"`, `versionCode=17`, `versionName="2.0.0"`
    - `android:debuggable=true` with AOT `libapp.so` + `libflutter.so` (**Flutter `profile` mode**, NOT `release` mode).
- **Release APK (`build/app/outputs/flutter-apk/app-release.apk`) & Production AAB (`SimpleAAC-v2.0.0-Production.aab`):**
  - `package="lk.yasas.simpleaac"`, `versionCode=17`, `versionName="2.0.0"`, `isMinifyEnabled = true` (R8), `isShrinkResources = true`.
- **`largeHeap` Check:**
  - Verified in `android/app/src/main/AndroidManifest.xml`: `android:largeHeap="true"` is **NOT** set.

## 2. Historical Profile-Mode Baseline (Not Release-Mode Evidence)
- Prior Galaxy A34 measurement on the `profile` DEV APK (`lk.yasas.simpleaac.dev`) recorded `287,763 KB` (~`281 MiB`) PSS with Skia Vulkan.
- Per release gate rules, this profile-mode number is **not** treated as production release-mode evidence.

## 3. True Release-Mode (`app-release.apk`) & Low-RAM Verification
| Check | Status | Notes |
|---|---|---|
| Galaxy A34 Release-Mode (`app-release.apk`) Startup, PSS/RSS, Frame Timings, Orientation/Folder Stress, Media Cleanup, Repeated Backup/Import | **NOT TESTED** | Physical Galaxy A34 (`192.168.8.118:44447`) is currently disconnected. |
| 1 GB / 2 GB Physical Low-RAM Device Profiling | **NOT TESTED** | No 1 GB or 2 GB physical Android devices connected. |
| 1 GB / 2 GB Android Emulator Profiling | **NOT TESTED** | Local Android SDK (`/home/yasas/.local/opt/android-sdk`) has no `emulator/` binary or `system-images/` installed (`~/.android/avd` empty). |
| Code-Level Memory-Safe Streaming & Archive Guards | **PASS** | `BackupService` & `GoogleDriveBackupManager` stream ZIPs in bounded chunks (256 KiB upload / 64 KiB download), enforce 250 MiB limit, and reject ZIP bombs/path traversal (`77/77` focused tests pass). |

## 4. Commands to Run Once Galaxy A34 Is Reconnected via ADB
```bash
# Install release APK (never uninstall existing user app if testing on dedicated device)
adb install -r build/app/outputs/flutter-apk/app-release.apk
# Cold startup timing
adb shell am force-stop lk.yasas.simpleaac
adb shell am start -W -n lk.yasas.simpleaac/com.example.simple_aac_app.MainActivity
# Memory & frame timings after board scrolling, folder navigation, rotation, backup/import
adb shell dumpsys meminfo lk.yasas.simpleaac
adb shell dumpsys gfxinfo lk.yasas.simpleaac framestats
```
