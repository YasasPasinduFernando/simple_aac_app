# Simple AAC v2.0.0 — Final Release Sign-Off

- **Application:** Simple AAC (`lk.yasas.simpleaac`)
- **Version:** `2.0.0+18` (`versionName: 2.0.0`, `versionCode: 18`)
- **Release Branch:** `release/play-store-v2.0.0`
- **Frozen Historical Branch:** `release/play-store-rc-20261121-v1.1.6` at `f40a6c6700754d13969f21d322e037dcc0c84680` (untouched)
- **Previous `versionCode: 17` Artifacts:** Archived in `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/archive-v2.0.0+17/` to prevent accidental upload.
- **Production AAB (`2.0.0+18`):** `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Production.aab`
  - **Size:** `94,605,826` bytes (`90.2 MiB`)
  - **SHA-256:** `4ee57b811b1496973cfc32ed3a8a1a2b159fffd82c43954211a9cc0ebb7f9fec`
  - **Upload Key SHA-1:** `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`
- **Release-Mode DEV APK (`2.0.0+18`):** `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Final-DEV.apk`
  - **Size:** `114,645,944` bytes (`109.3 MiB`), `NOT debuggable` (true release-mode `lk.yasas.simpleaac.dev`)
  - **SHA-256:** `cd3d7def754cb7a50e49acda72fd72cf6db8a4f5a86b8fb6e81cc2953b615190`

---

## Readiness Separation & Verdicts

| Readiness Stage | Verdict | Summary |
|---|---|---|
| **1. Local Technical Readiness** | **GO** | `dart analyze` (`0` issues), `863/863` active tests pass (`6` pre-existing skipped), `bundletool`/`aapt2` confirm `bluetooth`/`wifi`/`location` are `required="false"`, and Galaxy A34 true release-mode (`2.0.0+18`) interactive & performance checks passed. |
| **2. Google Play Internal Testing Readiness** | **GO** | Upload `SimpleAAC-v2.0.0-Production.aab` (`versionCode: 18`) to **Internal testing** to verify Google Play restores the 17 filtered devices, test Play-signed Drive OAuth, and verify live `16 -> 18` upgrade. |
| **3. Public Production Release Readiness** | **CONDITIONAL GO (HOLD FOR PLAY GATES)** | Hold Public Production rollout until Play Console confirms device count restoration, Play-signed Drive OAuth passes on Internal Testing, and live `16 -> 18` upgrade preserves data. |

---

## Complete Gate Classification

| Gate | Category | Status | Evidence / Notes |
|---|---|---|---|
| Dart Static Analysis (`dart analyze lib test`) | Automated | **PASS** | `0` issues found after `2.0.0+18` manifest fix. |
| Full Automated Regression Suite | Automated | **PASS** | `863` passed, `0` failed, `6` pre-existing skipped (`test/daily_actions_safe_integration_test.dart`). |
| Device Compatibility Fix (`bundletool` & `aapt2`) | Build / Manifest | **PASS** | `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required. |
| Galaxy A34 Interactive QA (`lk.yasas.simpleaac.dev` `2.0.0+18`) | Physical Device | **PASS (Tested Flows)** | Verified `v2.0.0` label, Visible Cards portrait & landscape + scrollbar, Portrait 1-col `1012x1013` (`1.00`), Keep Screen On `FLAG_KEEP_SCREEN_ON`, Landscape sidebar hide/reveal, Pin Mode lock/unpin, Edit Mode (`Undo`/`Done`/`Drop card to move up`), Search (`284` cards), Offline TTS (`en-US`/`si-LK`/`ta-IN`), App Folder export, Drive account UI (`yasasnew@gmail.com`), SAF picker cancel, MP4 rejection, and `Choose another file` retry. |
| WhatsApp Share & 2-Device Nearby Sharing | Physical Device | **NOT TESTED** | Requires second physical device / manual WhatsApp share sheet flow. |
| Galaxy A34 True Release-Mode Performance (`2.0.0+18`) | Release Performance | **PASS** | Cold start `1248 ms`, Warm/Hot `118 ms`, Idle PSS `239,187 KB` (`233.6 MiB`), Post-navigation PSS `212,741 KB` (`207.8 MiB`), `0` crashes/ANRs/OOMs. |
| 1 GB / 2 GB Low-RAM Physical / Emulator Profiling | Low-RAM Hardware | **NOT TESTED** | No 1 GB/2 GB physical devices attached; local SDK has no emulator/system images. |
| Play Console 17-Device Restoration Check | Google Play | **NOT TESTED** | Confirm in Play Console after uploading `versionCode: 18`. |
| Google Play-Signed OAuth (`drive.appdata`) Live Verification | Google Play | **NOT TESTED** | Requires Play Internal Testing build + Play App Signing SHA-1 & "In production" OAuth consent screen. |
| Live Play `v1.1.6+16` → `v2.0.0+18` In-Place Upgrade | Google Play | **NOT TESTED** | Verify via Play Internal Testing after taking a local backup first. |
