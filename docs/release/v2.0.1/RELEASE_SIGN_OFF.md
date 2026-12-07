# Simple AAC v2.0.1 — Final Release Sign-Off (`2.0.1+20`)

- **Application:** Simple AAC (`lk.yasas.simpleaac`)
- **Version:** `2.0.1+20` (`versionName: 2.0.1`, `versionCode: 20`)
- **Release Branch:** `release/play-store-v2.0.0`
- **Frozen Historical Branch:** `release/play-store-rc-20261121-v1.1.6` at `f40a6c6700754d13969f21d322e037dcc0c84680` (untouched)
- **Production AAB (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Production-v20.aab`
  - **Size:** `94,841,718` bytes (`90.4 MiB`)
  - **SHA-256:** `300d407ecda06f4eaf10d30999a50b840a58274212c01d5b615bdff84081ab9b`
  - **Upload Key SHA-1:** `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`
- **Release-Mode DEV APK (`2.0.1+20`):** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Final-DEV-v20.apk`
  - **Size:** `114,892,836` bytes (`109.6 MiB`), `NOT debuggable` (true release-mode `lk.yasas.simpleaac.dev`)
  - **SHA-256:** `47d6605cd26c8636e3077c30e2ca2bdfb2f73778b1515a2beccfb44e02ce3c84`
  - **DEV Signing Key SHA-1:** `22:E7:7B:72:2F:B0:6B:A5:F2:53:D0:6D:42:B7:B8:84:DF:AC:8A:59`

---

## Readiness Separation & Verdicts

| Readiness Stage | Verdict | Summary |
|---|---|---|
| **1. Local Technical Readiness** | **GO** | `dart analyze lib test` (`0` issues), `879/879` active tests pass (`6` pre-existing skipped), `bundletool`/`aapt2` confirm `minSdkVersion=24`, `targetSdkVersion=36`, and `bluetooth`/`wifi`/`location`/`camera`/`camera.autofocus` are `required="false"`. Scoped `Unlock Board` 4s inactivity auto-dismiss & outside-tap cancel, 30s live PIN cooldown, runtime `AppVersion`, and Android API 24–36 navigation bar contrast fixes are included in both final artifacts. |
| **2. Google Play Internal Testing Readiness** | **GO** | Upload `SimpleAAC-v2.0.1-Production-v20.aab` (`versionCode: 20`) to Internal Testing to verify Play-signed Drive OAuth and live `16/19 -> 20` upgrade. |
| **3. Public Production Release Readiness** | **CONDITIONAL GO (HOLD FOR LIVE & PLAY GATES)** | Hold Public Production rollout until manual on-device verification of `Unlock Board` auto-dismiss, Play-signed Google Drive OAuth, live Play upgrade, and physical/emulator no-screen-lock recovery are completed. |

---

## Complete Gate Classification & Limitations (`2.0.1+20`)

| Gate | Category | Status | Evidence / Notes |
|---|---|---|---|
| Dart Static Analysis (`dart analyze lib test`) | Automated (Final `v20`) | **PASS** | `No issues found!` on final `2.0.1+20` source. |
| Full Automated Regression Suite (`-j 1`) | Automated (Final `v20`) | **PASS** | `879` passed, `0` failed, `6` pre-existing skipped (`test/daily_actions_safe_integration_test.dart`). |
| Device Compatibility (`bundletool` & `aapt2`) | Build / Manifest (Final `v20`) | **PASS** | `minSdkVersion=24`, `targetSdkVersion=36`; `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required. |
| Pinned Board Unlock 4s Auto-Dismiss & Scope | Automated (Final `v20`) | **PASS** | Verified in `test/caregiver_lock_test.dart`: `Unlock Board` auto-dismisses after 4s inactivity (fade-out / reduced motion) and on outside tap while keeping board pinned and cooldown intact; Edit Mode & normal auth do NOT auto-dismiss. |
| Phone Screen-Lock Mode Inactivity Timeout | Platform Limitation | **SYSTEM CANCEL ONLY** | `KeyguardManager.createConfirmDeviceCredentialIntent` launches an external OS Activity and does not expose an official cross-API inactivity timeout or outside-tap API across Android 7–16; native OS Cancel/Back behavior is preserved. |
| No-Screen-Lock Device / Emulator Live Test | Low-Security Device | **NOT TESTED (Live)** | Covered by automated widget/unit tests (`test/caregiver_lock_test.dart`); no unsecured physical device or emulator available locally. |
| Google Play-Signed OAuth (`drive.appdata`) & Live Upgrade | Google Play | **NOT TESTED** | Pending Play Internal Testing upload of `versionCode: 20`. |
