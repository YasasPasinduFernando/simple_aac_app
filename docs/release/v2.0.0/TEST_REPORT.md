# Test Report — Simple AAC v2.0.0 (`2.0.0+18`)

## 1. Automated Verification (After `AndroidManifest.xml` & `2.0.0+18` Update)
- **Static Analysis:** `dart analyze lib test` → **PASS (`No issues found`)**
- **Complete Suite Command:** `NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test --no-pub -j 2`
- **Results:** **PASS (`863` passed, `0` failed, `6` pre-existing skipped in `test/daily_actions_safe_integration_test.dart`)**

## 2. Manifest & Device Compatibility Verification (`versionCode: 18`)
- Verified via `bundletool dump manifest` on `SimpleAAC-v2.0.0-Production.aab` and `aapt2 dump badging` on `app-release.apk`:
  - `uses-feature-not-required: android.hardware.bluetooth`
  - `uses-feature-not-required: android.hardware.wifi`
  - `uses-feature-not-required: android.hardware.location`
  - `uses-feature-not-required: android.hardware.camera`
  - `uses-feature-not-required: android.hardware.camera.autofocus`
  - Required features: `android.hardware.faketouch`, `android.hardware.microphone` (matching `v1.1.6+16`).

## 3. Physical Galaxy A34 (`SM_A346E`, `192.168.8.118:44447`) Interactive Verification
Executed on unlocked, unpinned Galaxy A34 (`lk.yasas.simpleaac.dev` `2.0.0+18` true release-mode, `versionCode=18`, `flags=[ HAS_CODE ... ]`, user data preserved; `lk.yasas.simpleaac` `v1.1.6+16` untouched):

| Flow | Status | Observed Evidence |
|---|---|---|
| Settings `v2.0.0` Version Label | **PASS** | `Settings\nSimple AAC Sri Lanka\nv2.0.0` verified in UI dump. |
| Visible Cards Dialog (Landscape) | **PASS** | Unclipped Live Board Preview, visible scrollbar, all 17 cards (`Snacks`, `Feelings`), `Cancel`/`Reset`/`Done` reachable. |
| Visible Cards / Manage Sub-cards (Portrait) | **PASS** | `Default > Drinks` (`10 of 10 visible`), Live Preview, `Select all`/`Clear all`/`Back`/`Done`. |
| Portrait 1-Column Square Cards | **PASS** | `Water` card measured `1012x1013` (`1.00` aspect ratio) at `Grid Columns = 1`, then restored to `5`. |
| Keep Screen On (`FLAG_KEEP_SCREEN_ON`) | **PASS** | Verified `mHoldScreenWindow` toggles cleanly between `Window{...MainActivity}` and `null`. |
| Landscape Sidebar Hide & Reveal | **PASS** | `Hide Bar` → `Show navigation bar` (`[2250,0][2340,1080]`) → restored sidebar. |
| Pinned Mode Protection | **PASS** | `Pin board` hid `Menu`/`Back`/`Orientation`; 1600ms long-press unpinned cleanly. |
| Edit Mode, Move Up & Undo/Done | **PASS** | Verified `Edit Words`, `Cancel`, `Undo`, `Done`, `Drop card to move up` without overlapping cards. |
| Multilingual Search & Large Board (`284` cards) | **PASS** | `Search Cards` found `284` total cards; query `"water"` returned `4 cards found`. |
| Offline Speech (`en-US`, `si-LK`, `ta-IN`) | **PASS** | `Offline Speech Test` showed `com.google.android.tts` with all 3 languages `Offline voice ready`. |
| Local Export Backup | **PASS** | `Export Backup` → `App Folder` saved backup cleanly. |
| Google Drive Account UI | **PASS** | Displayed `yasasnew@gmail.com` + `Switch Account` / `Disconnect Account` / `Back Up Now`. |
| SAF Picker Cancel, MP4 Rejection & Retry | **PASS** | `PickActivity` cancel safe; selecting `2626800.mp4` showed `Unsupported file`; `Choose another file` recovered without restart. |
| Open With (`ACTION_VIEW`) Intent Handling | **PASS** | Delivered to running `MainActivity` and displayed friendly `Could not import` dialog on inaccessible `file://` URI. |
| WhatsApp Sharing & 2-Device Nearby Sharing | **NOT TESTED** | Requires second physical device / manual WhatsApp share sheet flow. |
| Play-Signed Drive OAuth & `16 -> 18` Play Upgrade | **NOT TESTED** | Pending Play Internal Testing upload. |
