# Backup, Restore & Upgrade Integrity Report — Simple AAC v2.0.0 (`2.0.0+18`)

## 1. Automated Verification
- Full regression suite: `863` passed, `0` failed, `6` pre-existing skipped (`test/daily_actions_safe_integration_test.dart`), including all backup, Drive, memory-safety, animated GIF, external import, Managed Imports folder, and Caregiver Lock suites.
- `CardPackageService.appVersion` updated to `'2.0.0+18'` (manifest metadata only; `formatVersion: 1` compatibility preserved).

## 2. Physical Galaxy A34 Verification (`lk.yasas.simpleaac.dev` `2.0.0+18`)
- **In-Place Upgrade (`17 -> 18`):** Installed `SimpleAAC-v2.0.0-Final-DEV.apk` in-place via `adb install -r` without clearing data; all `284` cards, folders, settings, and `Keep Screen On` preference preserved.
- **Local Export Backup:** Verified `Export Backup` → `App Folder` saved backup cleanly.
- **Google Drive UI:** Verified `yasasnew@gmail.com` account card, `Switch Account`, `Disconnect Account`, and `Back Up Now`.
- **SAF Picker Cancel, MP4 Rejection & Retry:** Verified `PickActivity` cancellation, `Unsupported file` rejection on `2626800.mp4`, and `Choose another file` recovery without restarting.

## 3. Remaining Live Play Gates
| Gate | Status | Notes |
|---|---|---|
| Live Play-Signed Google Drive `appDataFolder` Backup & Restore | **NOT TESTED** | Pending Play Internal Testing build + Google Cloud OAuth verification. |
| Live Play In-Place Upgrade (`v1.1.6+16` → `v2.0.0+18`) | **NOT TESTED** | Pending Play Internal Testing upload (take a local backup from `v1.1.6+16` first). |
