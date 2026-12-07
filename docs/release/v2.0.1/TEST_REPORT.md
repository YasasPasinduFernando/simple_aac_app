# Test Report — Simple AAC v2.0.1 (`2.0.1+20`)

## 1. Automated Verification (on Final `2.0.1+20` Source)
- **Static Analysis:** `dart analyze lib test` → **PASS (`No issues found!`)**
- **Complete Suite Command:** `NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test --no-pub -j 2`
- **Results:** **PASS (`871` passed, `0` failed, `6` pre-existing skipped in `test/daily_actions_safe_integration_test.dart`)**
- **Caregiver Lock Regression Coverage (`test/caregiver_lock_test.dart`, `test/sharing_ui_and_caregiver_lock_test.dart`, `test/settings_drawer_expand_discovery_test.dart`):**
  - Custom numeric keypad (`48px` tonal keys) without `TextField`/IME, leading-zero PIN (`0321`), Clear/Backspace, wrong PIN retry.
  - Independent `Manage Caregiver Lock` and `Toggle Caregiver Lock` touch targets in `HomeDrawer`, plus opening Management sheet while Caregiver Lock is OFF without toggling protection.
  - Option ordering & recommendation: **"Create caregiver PIN"** (`Recommended`) displayed first, **"Use phone screen lock"** optional second in both first-enable and management dialogs.
  - First-time enable on unsecured device (`No screen lock set` → `Set up screen lock` / `Use app PIN instead`), PIN confirmation mismatch & match, zero silent `1234` fallback.
  - `Forgot PIN?` recovery via device auth (including no-screen-lock Settings return/cancel preserving existing PIN & protection; never auto-executes blocked action).
  - Legacy migration (hashes plaintext `pref_caregiver_fallback_pin` and removes plaintext; flags `legacyDefaultNotice` only for unambiguous legacy default fallback).
  - `640x360` landscape keypad @ `1.3x` text scale with zero overflow.

## 2. Manifest & Device Compatibility Verification (Final `versionCode: 20`)
- Verified via `bundletool dump manifest` on `SimpleAAC-v2.0.1-Production-v20.aab` and `aapt2 dump badging` / `apksigner verify` on `SimpleAAC-v2.0.1-Final-DEV-v20.apk`:
  - `minSdkVersion="24"`, `targetSdkVersion="36"`, `compileSdkVersion="36"`
  - `uses-feature-not-required`: `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus`
  - Required features: `android.hardware.faketouch`, `android.hardware.microphone`
  - `DEBUGGABLE_MATCHES=0` on release-mode DEV APK

## 3. Earlier Physical Galaxy A34 (`SM_A346E`, `192.168.1.164:5555`) Baseline Verification (`caaa9ab`)
Verified on the initial `2.0.1+20` (`caaa9ab`) release-mode DEV APK prior to the final UI polish and `MainActivity.kt` OEM hardening:
- `Settings → v2.0.1` label and split Caregiver Lock row (`Manage Caregiver Lock` + `Toggle Caregiver Lock`).
- `Enable Caregiver Lock` choice dialog and responsive numeric keypad in landscape (`mInputShown=false`, `mServedInputConnection=null`, zero Android IME).
- `0` crashes, `0` ANRs, `0` OOMs in `logcat`, and user confirmed working behavior in manual device testing.

## 4. Untested Live Gates
- **Final Polished Build on Physical Device:** **NOT TESTED** live (final UI polish & `MainActivity.kt` OEM fallback verified via automated tests and build/manifest checks; user will manually verify).
- **Physical/Emulator No-Screen-Lock Device:** **NOT TESTED** live (automated tests cover full flow).
- **Play-Signed Drive OAuth & Live Play Upgrade (`16/19 -> 20`):** **NOT TESTED** (pending Play Internal Testing upload).
