# Simple AAC v2.0.1 — Final Release Sign-Off (`2.0.1+20`)

- **Application:** Simple AAC (`lk.yasas.simpleaac`)
- **Version:** `2.0.1+20` (`versionName: 2.0.1`, `versionCode: 20`)
- **Release Branch:** `release/play-store-v2.0.0`
- **Frozen Historical Branch:** `release/play-store-rc-20261121-v1.1.6` at `f40a6c6700754d13969f21d322e037dcc0c84680` (untouched)
- **Production AAB (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Production-v20.aab`
  - **Size:** `94,798,087` bytes (`90.4 MiB`)
  - **SHA-256:** `1cc9fccba71d7276768a354349d605019c0eee7111f0a4ae7925112c7eb97682`
  - **Upload Key SHA-1:** `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`
- **Release-Mode DEV APK (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Final-DEV-v20.apk`
  - **Size:** `114,858,776` bytes (`109.5 MiB`), `NOT debuggable` (true release-mode `lk.yasas.simpleaac.dev`)
  - **SHA-256:** `98cc4fa6eb671f66c325960008a2f8ff9819c5450b86efdb8ded1b43d4f1980c`
  - **DEV Signing Key SHA-1:** `22:E7:7B:72:2F:B0:6B:A5:F2:53:D0:6D:42:B7:B8:84:DF:AC:8A:59`

---

## Readiness Separation & Verdicts

| Readiness Stage | Verdict | Summary |
|---|---|---|
| **1. Local Technical Readiness** | **GO** | `dart analyze lib test` (`0` issues), `871/871` active tests pass (`6` pre-existing skipped), `bundletool`/`aapt2` confirm `minSdkVersion=24`, `targetSdkVersion=36`, and `bluetooth`/`wifi`/`location`/`camera`/`camera.autofocus` are `required="false"`. Final UI polish ("Create caregiver PIN" `Recommended` first) and API 24–36 OEM `MainActivity.kt` hardening are included in both final artifacts. |
| **2. Google Play Internal Testing Readiness** | **GO** | Upload `SimpleAAC-v2.0.1-Production-v20.aab` (`versionCode: 20`) to Internal Testing to verify Play-signed Drive OAuth and live `16/19 -> 20` upgrade. |
| **3. Public Production Release Readiness** | **CONDITIONAL GO (HOLD FOR PLAY & NO-LOCK DEVICE GATES)** | Hold Public Production rollout until Play-signed Google Drive OAuth, live Play upgrade, user's final manual UI check, and physical/emulator no-screen-lock recovery are verified. |

---

## Complete Gate Classification (`2.0.1+20`)

| Gate | Category | Status | Evidence / Notes |
|---|---|---|---|
| Dart Static Analysis (`dart analyze lib test`) | Automated (Final `v20`) | **PASS** | `No issues found!` on final `2.0.1+20` source. |
| Full Automated Regression Suite | Automated (Final `v20`) | **PASS** | `871` passed, `0` failed, `6` pre-existing skipped (`test/daily_actions_safe_integration_test.dart`). |
| Device Compatibility (`bundletool` & `aapt2`) | Build / Manifest (Final `v20`) | **PASS** | `minSdkVersion=24`, `targetSdkVersion=36`; `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required. |
| Caregiver Lock Core Behavior (`caaa9ab` baseline) | Physical Device (`v20` initial) | **PASS** | Earlier Galaxy A34 (`lk.yasas.simpleaac.dev` `2.0.1+20` at `caaa9ab`) ADB & manual check verified `v2.0.1` label, split Caregiver Lock row, choice dialog, landscape numeric keypad (`mInputShown=false`), `0` crashes/ANRs/OOMs. |
| Final UI Polish & API 24–36 OEM Hardening | Physical Device (Final `v20`) | **NOT TESTED (Live)** | Covered by automated tests (`871` passed) and static/manifest verification; user opted to manually verify the final UI build. |
| No-Screen-Lock Device / Emulator Live Test | Low-Security Device | **NOT TESTED (Live)** | Covered by automated widget/unit tests (`test/caregiver_lock_test.dart`); no unsecured physical device or emulator available locally. |
| Google Play-Signed OAuth (`drive.appdata`) & Live Upgrade | Google Play | **NOT TESTED** | Pending Play Internal Testing upload of `versionCode: 20`. |
