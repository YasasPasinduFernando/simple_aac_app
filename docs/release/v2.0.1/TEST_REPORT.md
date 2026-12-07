# Test Report — Simple AAC v2.0.1 (`2.0.1+20`)

## 1. Automated Verification (on `2.0.1+20` Source)
- **Static Analysis:** `dart analyze lib test` → **PASS (`No issues found`)**
- **Complete Suite Command:** `NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test --no-pub -j 2`
- **Results:** **PASS (`869` passed, `0` failed, `6` pre-existing skipped in `test/daily_actions_safe_integration_test.dart`)**
- **Caregiver Lock Regression Coverage (`test/caregiver_lock_test.dart`, `test/sharing_ui_and_caregiver_lock_test.dart`, `test/settings_drawer_expand_discovery_test.dart`):**
  - Custom numeric keypad without `TextField`/IME, leading-zero PIN (`0321`), Clear/Backspace, wrong PIN retry.
  - Independent `Manage Caregiver Lock` and `Toggle Caregiver Lock` touch targets in `HomeDrawer`.
  - First-time enable on unsecured device (`No screen lock set` → `Set up screen lock` / `Use app PIN instead`), PIN confirmation mismatch & match, zero silent `1234` fallback.
  - `Forgot PIN?` recovery via device auth (never auto-executes blocked action).
  - Legacy migration (hashes plaintext `pref_caregiver_fallback_pin` and removes plaintext; flags `legacyDefaultNotice` only for unambiguous legacy default fallback).
  - `640x360` landscape keypad @ `1.3x` text scale with zero overflow.

## 2. Manifest & Device Compatibility Verification (`versionCode: 20`)
- Verified via `bundletool dump manifest` on `SimpleAAC-v2.0.1-Production-v20.aab` and `aapt2 dump badging` on `app-release.apk`:
  - `uses-feature-not-required`: `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus`
  - Required features: `android.hardware.faketouch`, `android.hardware.microphone`

## 3. Physical Galaxy A34 (`SM_A346E`, `192.168.1.164:5555`) Verification (`2.0.1+20`)
Installed `SimpleAAC-v2.0.1-Final-DEV-v20.apk` in-place (`versionCode=20`, `versionName=2.0.1`, `flags=[ HAS_CODE ... ]`, release mode, user data preserved):
- Verified `Settings → v2.0.1` label and split Caregiver Lock row (`Manage Caregiver Lock` + `Toggle Caregiver Lock`).
- Verified `Enable Caregiver Lock` choice dialog (`Use screen lock Recommended` / `Create custom PIN` / `Cancel`).
- Verified responsive numeric keypad in landscape (`mInputShown=false`, `mServedInputConnection=null`, zero Android IME).
- Verified `0` crashes, `0` ANRs, `0` OOMs in `logcat`.

## 4. Untested Live Gates
- **Physical/Emulator No-Screen-Lock Device:** **NOT TESTED** live (automated tests cover full flow).
- **Play-Signed Drive OAuth & Live Play Upgrade (`16/19 -> 20`):** **NOT TESTED** (pending Play Internal Testing upload).
