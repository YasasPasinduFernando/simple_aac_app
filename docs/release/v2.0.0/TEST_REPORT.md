# Test Report — Simple AAC v2.0.0 (`2.0.0+19`)

## 1. Automated Verification (Re-Run on `2.0.0+19` Source)
- **Static Analysis:** `dart analyze lib test` → **PASS (`No issues found`)**
- **Complete Suite Command:** `NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test --no-pub -j 2`
- **Results:** **PASS (`865` passed, `0` failed, `6` pre-existing skipped in `test/daily_actions_safe_integration_test.dart`)**
- **New Nearby Sharing Regression Tests (`test/nearby_sharing_test.dart`):**
  - `Scan again keeps Devices nearby visible without flashing readiness check and blocks duplicate rescans`
  - `Scan again still surfaces setup guidance if Bluetooth becomes disabled and ignores late callback after Cancel`

## 2. Manifest & Device Compatibility Verification (`versionCode: 19`)
- Verified via `bundletool dump manifest` on `SimpleAAC-v2.0.0-Production-v19.aab` and `aapt2 dump badging` on `app-release.apk`:
  - `uses-feature-not-required`: `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus`
  - Required features: `android.hardware.faketouch`, `android.hardware.microphone` (matching `v1.1.6+16` and preserving the 17 recovered devices).

## 3. Physical Galaxy A34 (`SM_A346E`, `192.168.8.118:32971`) Verification (`2.0.0+19`)
Installed `SimpleAAC-v2.0.0-Final-DEV-v19.apk` in-place (`versionCode=19`, `flags=[ HAS_CODE ... ]`, release mode, user data preserved):
- **Nearby Sharing Rescan (`Export Backup` → `Share Nearby`):**
  - `Devices nearby` opened cleanly; rapid repeated **Scan again** taps kept `Devices nearby` visible with **zero** `"Checking device readiness..."` flicker (`v19_rescan.png` + `uiautomator dump`).
  - `Cancel` closed discovery cleanly.
- **App Lifecycle & Feature Tips Resume:**
  - Switched to Android Settings and back, then `KEYCODE_HOME` and back: `PID 19636` remained unchanged across all transitions, sentence bar & navigation preserved, and Feature Tips did not reappear.
  - `dumpsys activity exit-info` confirmed the single earlier background restart (`17:19` / `17:27`) was Android `reason=3 (LOW_MEMORY)` at `importance=400`, with zero crashes.
- **Logcat Check:** `0` crashes (`FATAL EXCEPTION`), `0` ANRs, `0` OOMs in `lk.yasas.simpleaac.dev`.

## 4. Untested Gates
- **2-Device Nearby Transfer & WhatsApp Share:** **NOT TESTED** (no second physical device attached).
- **1 GB / 2 GB Low-RAM Devices / Emulators:** **NOT TESTED** (hardware & emulator images unavailable).
- **Play-Signed Drive OAuth & `16 -> 19` Play Upgrade:** **NOT TESTED** (pending Play Internal Testing upload).
