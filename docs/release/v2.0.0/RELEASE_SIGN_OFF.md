# Simple AAC v2.0.0 — Final Release Sign-Off (`2.0.0+19`)

- **Application:** Simple AAC (`lk.yasas.simpleaac`)
- **Version:** `2.0.0+19` (`versionName: 2.0.0`, `versionCode: 19`)
- **Release Branch:** `release/play-store-v2.0.0`
- **Frozen Historical Branch:** `release/play-store-rc-20261121-v1.1.6` at `f40a6c6700754d13969f21d322e037dcc0c84680` (untouched)
- **Archived Builds:** `versionCode: 17` (`archive-v2.0.0+17/`) and `versionCode: 18` (`archive-v2.0.0+18/`) archived separately.
- **Production AAB (`2.0.0+19`):** `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Production-v19.aab`
  - **Size:** `94,613,404` bytes (`90.2 MiB`)
  - **SHA-256:** `07ca55015f50171ef5ee1f58ae4b2621b79047104a8b147bfb6f109d57773324`
  - **Upload Key SHA-1:** `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`
- **Release-Mode DEV APK (`2.0.0+19`):** `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Final-DEV-v19.apk`
  - **Size:** `114,645,944` bytes (`109.3 MiB`), `NOT debuggable` (true release-mode `lk.yasas.simpleaac.dev`)
  - **SHA-256:** `bafc67f4b69c9827aac5ee494068242ccec9584db800107f8fc124aabcfef861`

---

## Readiness Separation & Verdicts

| Readiness Stage | Verdict | Summary |
|---|---|---|
| **1. Local Technical Readiness** | **GO** | `dart analyze` (`0` issues), `865/865` active tests pass (`6` pre-existing skipped), `bundletool`/`aapt2` confirm `bluetooth`/`wifi`/`location`/`camera` are `required="false"`, and Galaxy A34 `2.0.0+19` release-mode verification passed (including flicker-free Nearby `Scan again` and app-resume PID stability). |
| **2. Google Play Internal Testing Readiness** | **GO** | Replace `versionCode: 18` with `SimpleAAC-v2.0.0-Production-v19.aab` (`versionCode: 19`) in Play Console, verify Play-signed Drive OAuth, and verify live `16 -> 19` upgrade. |
| **3. Public Production Release Readiness** | **CONDITIONAL GO (HOLD FOR PLAY GATES)** | Hold Public Production rollout until Play-signed Google Drive OAuth and live `16 -> 19` Play Internal Testing upgrade data preservation are verified. |

---

## Complete Gate Classification (`2.0.0+19`)

| Gate | Category | Status | Evidence / Notes |
|---|---|---|---|
| Dart Static Analysis (`dart analyze lib test`) | Automated (`v19`) | **PASS** | `0` issues found on `2.0.0+19`. |
| Full Automated Regression Suite | Automated (`v19`) | **PASS** | `865` passed, `0` failed, `6` pre-existing skipped (`test/daily_actions_safe_integration_test.dart`). |
| Device Compatibility (`bundletool` & `aapt2`) | Build / Manifest (`v19`) | **PASS** | `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required (17 devices recovered on v18 preserved). |
| Nearby Sharing Rescan Flicker Fix | Physical Device (`v19`) | **PASS** | Verified on Galaxy A34 (`lk.yasas.simpleaac.dev` `2.0.0+19`): rapid `Scan again` keeps `Devices nearby` visible with zero `"Checking device readiness..."` flicker; `Cancel` clean. |
| App Resume & Feature Tips Lifecycle Audit | Physical Device (`v19` + `v18` logs) | **PASS** | `exit-info` proved the single prior restart was Android `reason=3 (LOW_MEMORY)` at `importance=400`. On `v19`, switching to Settings & Home preserved `PID 19636`, sentence bar, and zero duplicate Feature Tips. |
| Galaxy A34 True Release-Mode Performance (`v19`) | Release Performance (`v19`) | **PASS** | Cold start `409 ms`, Idle PSS `230,671 KB` (`225.3 MiB`), `0` crashes/ANRs/OOMs. |
| Prior Interactive QA Flows (19 Flows) | Physical Device (`v18`) | **PASS** | Verified on `2.0.0+18`: `v2.0.0` label, Visible Cards (landscape/portrait), Portrait 1-col `1.00` ratio, Keep Screen On, Sidebar hide/reveal, Pin Mode, Edit Mode, Search (`284` cards), Offline TTS (`en-US`/`si-LK`/`ta-IN`), Local Export, Drive UI, SAF MP4 rejection & retry. |
| 2-Device Nearby Transfer & WhatsApp Share | Physical Device | **NOT TESTED** | Requires second physical device / manual WhatsApp share sheet flow. |
| 1 GB / 2 GB Low-RAM Physical / Emulator Profiling | Low-RAM Hardware | **NOT TESTED** | No 1 GB/2 GB physical devices attached; local SDK has no emulator/system images. |
| Google Play-Signed OAuth (`drive.appdata`) Live Test | Google Play | **NOT TESTED** | Requires Play Internal Testing build + Play App Signing SHA-1 & "In production" OAuth consent screen. |
| Live Play `v1.1.6+16` → `v2.0.0+19` In-Place Upgrade | Google Play | **NOT TESTED** | Verify via Play Internal Testing after taking a local backup first. |
