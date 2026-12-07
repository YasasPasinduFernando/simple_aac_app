# Simple AAC v2.0.1 — Final Release Sign-Off (`2.0.1+20`)

- **Application:** Simple AAC (`lk.yasas.simpleaac`)
- **Version:** `2.0.1+20` (`versionName: 2.0.1`, `versionCode: 20`)
- **Release Branch:** `release/play-store-v2.0.0`
- **Frozen Historical Branch:** `release/play-store-rc-20261121-v1.1.6` at `f40a6c6700754d13969f21d322e037dcc0c84680` (untouched)
- **Production AAB (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Production-v20.aab`
  - **Size:** `94,780,754` bytes (`90.4 MiB`)
  - **SHA-256:** `a769cfb9263e754dc711347507de505555efbfdcd912197d739cbe94eb13e4e3`
  - **Upload Key SHA-1:** `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`
- **Release-Mode DEV APK (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Final-DEV-v20.apk`
  - **Size:** `114,858,644` bytes (`109.5 MiB`), `NOT debuggable` (true release-mode `lk.yasas.simpleaac.dev`)
  - **SHA-256:** `943e76ee8ac2f5a7d48b2ce510d1d7adb135bc8a9f0850719a39c1f9f3fe3763`

---

## Readiness Separation & Verdicts

| Readiness Stage | Verdict | Summary |
|---|---|---|
| **1. Local Technical Readiness** | **GO** | `dart analyze` (`0` issues), `869/869` active tests pass (`6` pre-existing skipped), `bundletool`/`aapt2` confirm `bluetooth`/`wifi`/`location`/`camera` are `required="false"`, and Galaxy A34 `2.0.1+20` release-mode verification passed (split Caregiver Lock row, First-Enable choice, responsive numeric keypad with zero Android IME, `v2.0.1` label, 0 crashes/ANRs/OOMs). |
| **2. Google Play Internal Testing Readiness** | **GO** | Upload `SimpleAAC-v2.0.1-Production-v20.aab` (`versionCode: 20`) to Internal Testing to verify Play-signed Drive OAuth and live `16/19 -> 20` upgrade. |
| **3. Public Production Release Readiness** | **CONDITIONAL GO (HOLD FOR PLAY & NO-LOCK DEVICE GATES)** | Hold Public Production rollout until Play-signed Google Drive OAuth, live Play upgrade, and physical/emulator no-screen-lock recovery are verified. |

---

## Complete Gate Classification (`2.0.1+20`)

| Gate | Category | Status | Evidence / Notes |
|---|---|---|---|
| Dart Static Analysis (`dart analyze lib test`) | Automated (`v20`) | **PASS** | `0` issues found on `2.0.1+20`. |
| Full Automated Regression Suite | Automated (`v20`) | **PASS** | `869` passed, `0` failed, `6` pre-existing skipped (`test/daily_actions_safe_integration_test.dart`). |
| Device Compatibility (`bundletool` & `aapt2`) | Build / Manifest (`v20`) | **PASS** | `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required. |
| Caregiver Lock Split Row, First-Enable & Custom PIN Keypad | Physical Device (`v20`) | **PASS** | Verified on Galaxy A34 (`lk.yasas.simpleaac.dev` `2.0.1+20`): `v2.0.1` pill, split `Manage Caregiver Lock` + `Toggle Caregiver Lock`, `Enable Caregiver Lock` choice, landscape numeric keypad with `mInputShown=false` (zero Android IME), `0` crashes/ANRs/OOMs. |
| No-Screen-Lock Device / Emulator Live Test | Low-Security Device | **NOT TESTED (Live)** | Covered by automated widget/unit tests (`test/caregiver_lock_test.dart`); no unsecured physical device or emulator available locally. |
| Google Play-Signed OAuth (`drive.appdata`) & Live Upgrade | Google Play | **NOT TESTED** | Pending Play Internal Testing upload of `versionCode: 20`. |
