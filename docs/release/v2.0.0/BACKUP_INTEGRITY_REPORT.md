# Backup, Restore & Upgrade Integrity Report — Simple AAC v2.0.0

## 1. Automated Verification (Re-Verified in Final Gate)
- **Focused Suite Result:** **PASS (`77/77` passed, `0` failed)** across:
  - `test/drive_backup_service_test.dart`
  - `test/memory_safe_backup_and_import_test.dart`
  - `test/release_qa_backup_restore_test.dart`
  - `test/card_package_service_test.dart`
  - `test/animated_media_backup_test.dart`
  - `test/global_label_color_backup_restore_verification_test.dart`
  - `test/caregiver_lock_test.dart`
  - `test/managed_imports_folder_test.dart`
  - `test/external_import_test.dart`
- **Verified Behaviors:**
  - File-based `buildBackupZipFile`, `inspectBackupZipFile`, and `restoreFromZipFile` round-trips for cards, nested folders, images, animated GIFs, audio recordings, and global label colors.
  - Pre-restore safety snapshot (`createPreRestoreSafetySnapshot`) creation before destructive restore.
  - Rejection of ZIP bombs (excessive compression ratio), path traversal entries, duplicate ZIP entries, truncated/corrupted files, unrelated ZIPs, and MP3/MP4 files without mutating existing data.
  - Managed `Imports` folder routing for standalone shared cards vs hierarchy preservation for folder packages.
  - `CardPackageService.appVersion` updated to `'2.0.0+17'` in manifest metadata only, preserving `formatVersion: 1` compatibility.

## 2. Code-Level `v1.1.6+16` → `v2.0.0+17` Upgrade Compatibility
Diffed `release/play-store-rc-20261121-v1.1.6..HEAD`:
- **Package ID & Versioning:** `applicationId = "lk.yasas.simpleaac"`, `versionCode` `16 → 17`, `versionName` `1.1.6 → 2.0.0`.
- **Caregiver Lock & PIN:** `lib/services/caregiver_lock_service.dart` made zero storage/key changes (UI spacing only).
- **Card & Settings Storage:** `lib/services/card_storage_service.dart` preserves `aac_cards_v1.json`, `.bak`, `visibleCardIdsByParent`, and `_syncLegacyCards`, and creates `.pre_repair.bak` before repairing any duplicate/empty card IDs.

## 3. Live Device & Play-Signed Backup/Upgrade Gates
| Gate | Status | Notes |
|---|---|---|
| Live Play-Signed Google Drive `appDataFolder` Backup & Restore | **NOT TESTED** | Requires Google Play Internal Testing build + Google Cloud OAuth verification. |
| Live In-Place Upgrade (`v1.1.6+16` → `v2.0.0+17`) via Google Play | **NOT TESTED** | Must be verified on Play Internal Testing after taking a recoverable local backup first. |
| Live Galaxy A34 Local Backup/Restore & WhatsApp/Open-With/Nearby Imports | **NOT TESTED** | Galaxy A34 disconnected during this gate. |
