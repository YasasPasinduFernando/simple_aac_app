# Test Report — Simple AAC v2.0.1 (`2.0.1+20`)

## 1. Automated Verification (on Final `2.0.1+20` Source)
- **Static Analysis:** `dart analyze lib test` → **PASS (`No issues found!`)**
- **Focused Suite:** `flutter test --no-pub test/caregiver_lock_test.dart test/sharing_ui_and_caregiver_lock_test.dart` → **PASS (`18/18` passed)**
- **Complete Suite Command:** `NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test --no-pub -j 1`
- **Results:** **PASS (`873` passed, `0` failed, `6` pre-existing skipped in `test/daily_actions_safe_integration_test.dart`)**
  *(Note: An earlier `-j 2` run hit a `< 200ms` wall-clock contention spike in `extreme_scale_and_recycle_bin_stress_test.dart`; re-running with `-j 1` passed all `873` active tests cleanly.)*
- **Caregiver Lock Regression Coverage (`test/caregiver_lock_test.dart`, `test/sharing_ui_and_caregiver_lock_test.dart`, `test/settings_drawer_expand_discovery_test.dart`):**
  - Automatic verification/advancement on 4th digit without a redundant `Unlock` / `Continue` / `Save PIN` button.
  - Rapid-tap & duplicate submission guard while async validation is in flight (`_submitting` disables keypad and Cancel).
  - Incorrect PIN feedback: 300 ms horizontal shake animation, error-color indicator highlight, reserved fixed-height error slot (zero dialog resize/jump), reduced-motion (`disableAnimations`) bypass, and automatic entry clearing.
  - Legacy non-4-digit PIN compatibility (retains explicit submit button when `pinLength != 4`).
  - Independent `Manage Caregiver Lock` and `Toggle Caregiver Lock` touch targets, Management sheet while OFF, `"Create caregiver PIN"` (`Recommended`) first-option ordering, `Forgot PIN?` recovery, legacy `1234` migration, and `640x360` landscape keypad @ `1.3x` text scale.

## 2. Manifest & Device Compatibility Verification (Final `versionCode: 20`)
- Verified via `bundletool dump manifest` on `SimpleAAC-v2.0.1-Production-v20.aab` and `aapt2 dump badging` / `apksigner verify` on `SimpleAAC-v2.0.1-Final-DEV-v20.apk`:
  - `minSdkVersion="24"`, `targetSdkVersion="36"`, `compileSdkVersion="36"`
  - `uses-feature-not-required`: `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus`
  - Required features: `android.hardware.faketouch`, `android.hardware.microphone`
  - `DEBUGGABLE_MATCHES=0` on release-mode DEV APK

## 3. Earlier Physical Galaxy A34 (`SM_A346E`, `192.168.1.164:5555`) Verification (`caaa9ab` / `f79faa3`)
Verified via ADB before the final auto-PIN keypad refinement:
- In-place release-mode install (`versionCode=20`, `versionName=2.0.1`), `Manage Caregiver Lock` option ordering (`Switch to caregiver PIN` / `Recommended` first), native OS screen-lock prompt on method switch, `mInputShown=false` on Flutter dialogs, and `LOGCAT_CLEAN=1`.

## 4. Untested Live Gates
- **Final Auto-PIN Interaction on Physical Device:** **NOT TESTED** live (user will manually verify on phone).
- **Physical/Emulator No-Screen-Lock Device:** **NOT TESTED** live (automated tests cover full flow).
- **Play-Signed Drive OAuth & Live Play Upgrade (`16/19 -> 20`):** **NOT TESTED** (pending Play Internal Testing upload).
