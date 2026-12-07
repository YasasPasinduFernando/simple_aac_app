# Simple AAC v2.0.1 — Final Release Sign-Off (`2.0.1+20`)

- **Application:** Simple AAC (`lk.yasas.simpleaac`)
- **Version:** `2.0.1+20` (`versionName: 2.0.1`, `versionCode: 20`)
- **Release Branch:** `release/play-store-v2.0.0`
- **Frozen Historical Branch:** `release/play-store-rc-20261121-v1.1.6` at `f40a6c6700754d13969f21d322e037dcc0c84680` (untouched)
- **Production AAB (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Production-v20.aab`
  - **Size:** `94,800,170` bytes (`90.4 MiB`)
  - **SHA-256:** `dcd7e739396e495513baf22bd085229259b7205ac88ec36f27fdfa0b76459ffd`
  - **Upload Key SHA-1:** `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`
- **Release-Mode DEV APK (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Final-DEV-v20.apk`
  - **Size:** `114,858,776` bytes (`109.5 MiB`), `NOT debuggable` (true release-mode `lk.yasas.simpleaac.dev`)
  - **SHA-256:** `ffad0defd486661d4d1a5c678b314081a11f1dd9bf2f6241f5e197c735514c6f`
  - **DEV Signing Key SHA-1:** `22:E7:7B:72:2F:B0:6B:A5:F2:53:D0:6D:42:B7:B8:84:DF:AC:8A:59`

---

## Readiness Separation & Verdicts

| Readiness Stage | Verdict | Summary |
|---|---|---|
| **1. Local Technical Readiness** | **GO** | `dart analyze lib test` (`0` issues), `873/873` active tests pass (`6` pre-existing skipped), `bundletool`/`aapt2` confirm `minSdkVersion=24`, `targetSdkVersion=36`, and `bluetooth`/`wifi`/`location`/`camera`/`camera.autofocus` are `required="false"`. Automatic 4-digit PIN verification, error shake + reserved error slot, and API 24–36 OEM hardening are included in both final artifacts. |
| **2. Google Play Internal Testing Readiness** | **GO** | Upload `SimpleAAC-v2.0.1-Production-v20.aab` (`versionCode: 20`) to Internal Testing to verify Play-signed Drive OAuth and live `16/19 -> 20` upgrade. |
| **3. Public Production Release Readiness** | **CONDITIONAL GO (HOLD FOR PLAY & NO-LOCK DEVICE GATES)** | Hold Public Production rollout until Play-signed Google Drive OAuth, live Play upgrade, user's manual phone check of the auto-PIN interaction, and physical/emulator no-screen-lock recovery are verified. |

---

## Complete Gate Classification (`2.0.1+20`)

| Gate | Category | Status | Evidence / Notes |
|---|---|---|---|
| Dart Static Analysis (`dart analyze lib test`) | Automated (Final `v20`) | **PASS** | `No issues found!` on final `2.0.1+20` source. |
| Full Automated Regression Suite (`-j 1`) | Automated (Final `v20`) | **PASS** | `873` passed, `0` failed, `6` pre-existing skipped (`test/daily_actions_safe_integration_test.dart`). |
| Device Compatibility (`bundletool` & `aapt2`) | Build / Manifest (Final `v20`) | **PASS** | `minSdkVersion=24`, `targetSdkVersion=36`; `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required. |
| Caregiver Lock Baseline & Management (`caaa9ab` / `f79faa3`) | Physical Device (`SM_A346E`) | **PASS** | Verified on Galaxy A34 (`lk.yasas.simpleaac.dev` `2.0.1+20`): `v2.0.1`, split Caregiver Lock row, `"Create caregiver PIN"` (`Recommended`) ordering, native OS prompt on method switch, `mInputShown=false` on Flutter dialogs, `0` crashes/ANRs/OOMs. |
| Auto-PIN 4th-Digit Verification & Shake Feedback | Physical Device (Final `v20`) | **NOT TESTED (Live)** | Covered by automated tests (`873` passed, including auto-submit, rapid-tap lock, zero-resize error slot, reduced motion, and legacy non-4-digit compatibility); user will manually verify on phone. |
| No-Screen-Lock Device / Emulator Live Test | Low-Security Device | **NOT TESTED (Live)** | Covered by automated widget/unit tests (`test/caregiver_lock_test.dart`); no unsecured physical device or emulator available locally. |
| Google Play-Signed OAuth (`drive.appdata`) & Live Upgrade | Google Play | **NOT TESTED** | Pending Play Internal Testing upload of `versionCode: 20`. |
