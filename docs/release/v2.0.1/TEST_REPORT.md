# Test Report — Simple AAC v2.0.1 (`2.0.1+20`)

## 1. Automated Verification (on Final `2.0.1+20` Source)
- **Static Analysis:** `dart analyze lib test` → **PASS (`No issues found!`)**
- **Focused Suite:** `flutter test --no-pub test/caregiver_lock_test.dart test/sharing_ui_and_caregiver_lock_test.dart` → **PASS (`19/19` passed)**
- **Complete Suite Command:** `NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test --no-pub -j 1`
- **Results:** **PASS (`877` passed, `0` failed, `6` pre-existing skipped in `test/daily_actions_safe_integration_test.dart`)**
- **Caregiver Lock & Cooldown Coverage (`test/caregiver_lock_test.dart`, `test/sharing_ui_and_caregiver_lock_test.dart`):**
  - 5 failed PIN attempts trigger a 30-second cooldown with a live 1s countdown, disable all numeric keys + `Clear` + `Backspace` with theme-aware disabled styling, keep `Cancel` & `Forgot PIN?` enabled, persist across dialog dismissal and simulated app restart (`SharedPreferences`), and automatically restore keypad availability + clear the error when expired.
  - Automatic 4-digit PIN verification/advancement, rapid-tap lock, 300 ms shake + reserved error slot (no dialog resize), reduced motion, legacy non-4-digit submit button compatibility, split `Manage`/`Toggle` targets, `"Create caregiver PIN"` (`Recommended`) first-option ordering, `Forgot PIN?` recovery, and `640x360` landscape keypad @ `1.3x` text scale.
- **Version Display & System UI Coverage (`test/app_version_and_system_ui_test.dart`):**
  - `AppVersion` synchronizes `HomeDrawer` (`v2.0.1` / `Version 2.0.1`) and `CardPackageService.appVersion` (`2.0.1+20`); `UiModeHelper.buildOverlayStyle` enforces Light, Dark, Custom, and API 24–26 contrast.

## 2. Manifest & Device Compatibility Verification (Final `versionCode: 20`)
- Verified via `bundletool dump manifest` on `SimpleAAC-v2.0.1-Production-v20.aab` and `aapt2 dump badging` / `apksigner verify` on `SimpleAAC-v2.0.1-Final-DEV-v20.apk`:
  - `minSdkVersion="24"`, `targetSdkVersion="36"`, `compileSdkVersion="36"`
  - `uses-feature-not-required`: `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus`
  - Required features: `android.hardware.faketouch`, `android.hardware.microphone`
  - `DEBUGGABLE_MATCHES=0` on release-mode DEV APK

## 3. Untested Live Gates
- **Physical/Emulator No-Screen-Lock Device:** **NOT TESTED** live (automated tests cover full flow).
- **Play-Signed Drive OAuth & Live Play Upgrade (`16/19 -> 20`):** **NOT TESTED** (pending Play Internal Testing upload).
