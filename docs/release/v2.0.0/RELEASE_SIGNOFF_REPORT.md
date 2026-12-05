# Simple AAC v2.0.0 — Final Release Candidate Sign-Off Report

## A. Executive Release Summary
- **Release Candidate Version:** `2.0.0+17` (`versionName: 2.0.0`, `versionCode: 17` — sequential increment over `1.1.6+16`; Play Console release-track `versionCode` confirmation remains a pre-upload gate)
- **Branch:** `release/play-store-v2.0.0`
- **Frozen Production Branch:** `release/play-store-rc-20261121-v1.1.6` at `f40a6c6700754d13969f21d322e037dcc0c84680` (untouched)
- **Overall Release Verdict:** **CONDITIONAL GO**
  - All automated static analysis (`dart analyze lib test`), full Flutter regression tests (`863 passed, 6 skipped, 0 failed`), R8 release APK compilation, and release AAB compilation succeeded cleanly.
  - Remaining pre-publication gates requiring an unlocked physical device / Play Console access are explicitly documented in Section J (`Manual File Picker` on-device interaction after the `9489` fix, Play-signed Google Drive OAuth, Play Console `versionCode` verification, and low-RAM physical device profiling).

---

## B. Complete Feature Inventory
| Feature Area | Implementation | Automated Test Evidence | Physical Device / Live Status | Status |
|---|---|---|---|---|
| **Offline Feature Discovery Tips** | `lib/services/feature_tips_service.dart`, `lib/widgets/feature_tips_dialog.dart`, `lib/widgets/home_drawer.dart`, `lib/pages/home_page.dart` | `test/feature_tips_test.dart` (6/6 passed: 1/session, rotation, Next/Prev/Close, persistent checkbox, Settings toggle, manual viewer, external-import suppression, EN/SI/TA, `640x360` scrollbar) | Installed in `SimpleAAC-v2.0.0-Final-DEV.apk`; visual check pending device unlock | **PASS (Automated)** |
| **Manual Shared-Card Picker (`ACTION_OPEN_DOCUMENT`)** | `ExternalImportHandler.kt` (`REQUEST_CODE_PICK_ARCHIVE = 9489`, `pendingPickResult = null` on `attachChannel`, `try/catch Throwable`), `home_page.dart` | `test/invalid_file_import_anr_test.dart` (5/5 passed including sequential `UNSUPPORTED_FORMAT` → `cancelled` → valid `.simpleaac.zip` retries) | Root cause `9487` collision confirmed via `SimpleAACPicker` logcat on Galaxy A34; post-fix APK installed, awaiting unlocked UI confirmation | **CONDITIONAL (Post-fix UI check pending unlock)** |
| **Unsupported-File ANR Prevention** | 4-byte ZIP magic check + bounded streaming (`100 MB` card / `250 MB` backup) on `ioExecutor` in `ExternalImportHandler.kt` & `CardPackageService` | `test/invalid_file_import_anr_test.dart` (MP4, MP4-as-ZIP, binary-as-SACC, empty, truncated, unrelated ZIP, oversized) | Resolved in `65a007d`; picker routing fixed in `9ba8ce9` | **PASS (Automated)** |
| **Android Open With / Share / WhatsApp / Imports Folder** | `ExternalImportHandler.kt`, `ExternalImportPage`, `CardPackageService` | `test/external_import_flow_test.dart`, `test/card_package_service_test.dart` | Confirmed working by user testing prior to freeze | **PASS** |
| **Nearby Sharing (Offline P2P)** | `NearbySharingManager.kt`, `NearbySharingService`, `NearbyTransferDialog` | `test/nearby_sharing_test.dart` | Confirmed working by user testing prior to freeze | **PASS** |
| **Google Drive Personal Backup & Restore** | `GoogleDriveBackupManager.kt`, `GoogleDriveBackupService`, `GoogleDriveBackupPage` (`appDataFolder` scope) | `test/google_drive_backup_test.dart`, `test/dialog_scrolling_keyboard_test.dart` | DEV OAuth tested; Play-signed OAuth gated on Play internal track | **CONDITIONAL (Play-signed OAuth)** |
| **Local ZIP Backup, Transactional Restore & Safety Snapshot** | `BackupService` | `test/backup_restore_test.dart`, `test/recycle_bin_audit_test.dart` | Verified in automated suite | **PASS** |
| **Responsive Card Grid & Portrait 1-Col Square Ratio** | `home_page.dart` (`isLandscapeViewport` scoped `1.8/2.2` vs portrait 1-col `0.86/1.0`) | `test/responsive_card_rendering_test.dart` (10/10 passed) | Verified in widget suite across 1–30 columns | **PASS (Automated)** |
| **Convert to Folder & Add? Responsive Dialog** | `NestingConfirmationDialog` using `ResponsiveScrollDialog` (`home_page.dart`) | `test/dialog_scrolling_keyboard_test.dart` (`640x360` landscape @ `1.3x` text scale, `DialogScrollbar`, 0 overflow) | Installed in DEV APK | **PASS (Automated)** |
| **Move Up Destination Feedback, View Action & Drag Hint** | `_handleMoveCardUp`, `_navigateToFolderIdPath`, `_buildDragBreadcrumbHintSticker` (`IgnorePointer`) | `test/subcards_management_safeguards_test.dart` (14/14 passed) | Installed in DEV APK | **PASS (Automated)** |
| **Gentle Card Row Alignment & Dense Grid Label Suggestion** | `home_page.dart` | `test/gentle_row_alignment_test.dart`, `test/dense_grid_overlay_suggestion_test.dart` | Verified in automated suite | **PASS (Automated)** |
| **Multilingual Search (EN/SI/TA), TTS & Smart Object Detection** | `CardSearchPage`, `SpeechEngine`, `CameraObjectHelper` | `test/card_search_test.dart`, `test/multilingual_concept_service_test.dart` | Verified in automated suite | **PASS (Automated)** |
| **Caregiver Lock, Pinned Child Mode & 30-Day Recycle Bin** | `CaregiverLockService`, `RecycleBinService`, `RecycleBinPage` | `test/caregiver_lock_test.dart`, `test/pinned_child_mode_navigation_test.dart`, `test/recycle_bin_audit_test.dart` | Verified in automated suite | **PASS (Automated)** |
| **Keep Screen On (Native Window Flag)** | `MainActivity.kt` (`FLAG_KEEP_SCREEN_ON`), `UiModeHelper`, `HomeDrawer`, `LandscapeMenu` | `test/keep_screen_on_test.dart` (2/2 passed: default OFF, Settings/Sidebar sync, persistence, Pinned Mode lock, EN/SI/TA tip) | Installed in `SimpleAAC-v2.0.0-Final-DEV.apk`; timeout test pending device unlock | **PASS (Automated)** |

---

## C. Automated Test & Static Analysis Report
- **Static Analysis:** `dart analyze lib test` → **No issues found** (0 errors, 0 warnings, 0 lints).
- **Complete Flutter Regression Suite (`NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test --no-pub -j 2`):**
  - **Passed:** `863`
  - **Failed:** `0`
  - **Skipped:** `6` (2 skipped `group(...)` blocks containing 6 tests in `test/daily_actions_safe_integration_test.dart` lines 120 and 285, marked `skip: 'Pending post-1.1.5 daily actions manifest expansion'`; low release risk as daily actions manifest expansion is not part of v2.0.0).
  - **Duration:** `3m 19s`
- **Android Release Compilation:**
  - `flutter build apk --release --no-pub` (R8 minification & resource shrinking enabled): **Succeeded** (`118.3s`).
  - `flutter build appbundle --release --no-pub`: **Succeeded** (`14.9s`).

---

## D. Performance, RAM & Low-Memory Assessment
- **Architecture & Memory Safeguards Verified in Source:**
  - `android:largeHeap` is **not** enabled.
  - External file staging (`ExternalImportHandler.kt`) streams via `32 KB` buffer on `ioExecutor`, inspects the 4-byte ZIP signature (`PK\x03\x04` / `0506` / `0708`) on the first read before writing to private cache, and enforces `100 MB` (shared packages) / `250 MB` (full backups) limits during streaming—never loading entire archives into RAM or passing raw archive bytes over `MethodChannel`.
  - Adaptive image cache sizing in `lib/main.dart` (`PaintingBinding.instance.imageCache.maximumSize`).
- **Physical Device Measurements:**
  - Connected device: Samsung Galaxy A34 5G (`SM_A346E`, `192.168.8.118:44447`). Live `dumpsys meminfo` / FrameStats / endurance profiling was **blocked** during this session because the device was on the Android lockscreen (`NotificationShade`).
  - Dedicated 1 GB / 2 GB physical device testing: **NOT TESTED** (hardware unavailable in this environment).

---

## E. Data Integrity, Backup & Archive Security
- Pre-restore safety snapshots and rollback are verified by `test/backup_restore_test.dart` and `test/recycle_bin_audit_test.dart`.
- Path-traversal (`..`), oversized entries, ZIP-bomb decompressed-byte limits, and empty/corrupted archives are rejected before mutating board state (`test/invalid_file_import_anr_test.dart`).
- `FeatureTipsService` stores only two local `SharedPreferences` keys (`show_startup_tips`, `last_startup_tip_index`) and does not alter backup schemas or export PINs/secrets.

---

## F. UI & Accessibility Report
- `ResponsiveScrollDialog` + `DialogScrollbar` verified across constrained landscape (`640x360`, `832x384`) and `1.3x`–`1.4x` text scaling in `test/dialog_scrolling_keyboard_test.dart` and `test/feature_tips_test.dart`.
- Portrait 1-column square aspect ratio (`~1:1`), landscape 1-column responsiveness, and 1–30 column grids verified in `test/responsive_card_rendering_test.dart`.
- Drag breadcrumb hint (`drag_breadcrumb_hint_sticker`) uses `IgnorePointer(ignoring: true)` in a `Stack` overlay so it never shifts grid layout or blocks drop targets.

---

## G. Security & Privacy Review
- **Zero new dependencies** added to `pubspec.yaml`.
- **Zero new permissions** added to `AndroidManifest.xml` (legacy `READ_EXTERNAL_STORAGE`, `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_VISUAL_USER_SELECTED` remain explicitly removed via `tools:node="remove"`).
- **Google Drive Scope:** Restricted to `DRIVE_APPDATA_SCOPE` (private `appDataFolder`). Feature Tips accurately describe this as private app-data storage requiring internet and the user's Google account, without claiming end-to-end or password encryption.
- **No temporary diagnostic logging** remains in `MainActivity.kt`, `ExternalImportHandler.kt`, or `home_page.dart`.

---

## H. Crash, ANR & Endurance Summary
- **Manual Picker Request-Code Collision Fixed:** `REQUEST_CODE_PICK_ARCHIVE` moved from `9487` (collided with `GoogleDriveBackupManager.REQUEST_CODE_CHOOSE_ACCOUNT`) to `9489`.
- **Empty-Folder Fade-Out `RangeError` Fixed:** Added bounds guard in `home_page.dart` `itemBuilder` when moving the last card out of a folder during `AnimatedSwitcher` transition.
- **Observed Test-Suite Crashes / Unhandled Exceptions:** `0`.
- **Long-Duration (30–60 min) Physical Endurance Run:** **NOT TESTED** (blocked on unlocked physical device).

---

## I. Artifact & Git Report
| Artifact | Package ID | Size (Bytes / Human) | SHA-256 |
|---|---|---|---|
| `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Final-DEV.apk` (`profile` release-mode Dart) | `lk.yasas.simpleaac.dev` | `165,315,128` bytes (`157.7 MiB`) | `dc17b40313167a0242e940bc6b6724f578ceef801b8f4bb476a976818bc7b66a` |
| `build/app/outputs/flutter-apk/app-release.apk` (`release` R8 universal) | `lk.yasas.simpleaac` | `114,645,860` bytes (`109.3 MiB`) | `2494adcad1dffc0c25db3993d4f1af373a5e872f6127d71c0feae54c1a51b5d0` |
| `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Production.aab` (`release` R8 App Bundle) | `lk.yasas.simpleaac` | `94,605,575` bytes (`90.2 MiB`) | `09179b723bd33e79793d097a8604f08fcc38701d8792075bc5040ef5b3ada165` |

- **Frozen Production Branch:** `release/play-store-rc-20261121-v1.1.6` remains at `f40a6c6700754d13969f21d322e037dcc0c84680` (unchanged).
- **Uncommitted QA PNGs:** Existing modified QA screenshots under `docs/qa/` preserved uncommitted as requested.

---

## J. Final Quality Gates
| Quality Gate | Classification | Evidence / Notes |
|---|---|---|
| Static Analysis (`dart analyze lib test`) | **PASS** | 0 issues found |
| Automated Regression Suite (`863` tests) | **PASS** | 863 passed, 0 failed, 6 skipped (pre-existing daily actions manifest) |
| Feature Tips Enhancement & Freeze | **PASS** | Offline catalogue, 1/session, persistent checkbox, Settings toggle & manual browser, EN/SI/TA, tests passed |
| R8 Release APK & AAB Compilation | **PASS** | Both built and hashed cleanly (`2.0.0+17`) |
| Security, Permissions & Manifest Audit | **PASS** | 0 new permissions, 0 new dependencies, `largeHeap` disabled |
| Physical Galaxy A34 Post-Fix UI & Endurance Verification | **BLOCKED** | APK installed in-place on `192.168.8.118:44447`; device on lockscreen (`NotificationShade`) |
| Play Console `versionCode` & Play-Signed OAuth Verification | **NOT TESTED** | Requires Google Play Console / internal-track signed build |
| Dedicated 1 GB / 2 GB Physical Low-RAM Profiling | **NOT TESTED** | Physical low-RAM device unavailable |

---

## K. Feature-to-Tip Coverage Report (`FeatureTipsService.catalogue`, 27 Offline Tips)
All 27 tips are localized in EN/SI/TA, stored offline with zero extra assets/dependencies, and verified by `test/feature_tips_test.dart`.
- **Appearance & Personalization:** `personalize_custom_colours`, `colour_vision_and_text`, `labels_below_for_dense_grids`, `picture_only_sentence_and_cards` (`HomeDrawer` / `PersonalizeSetupDialog` / `ColorVisionDialog` → Show me: Settings / Colour Vision).
- **Display & Navigation:** `fullscreen_mode`, `landscape_panel_toggle`, `grid_columns_and_alignment`, `visible_cards_count`, `orientation_and_dpad_navigation`, `pin_mode_back_lock_and_drawer_expand` (`HomePage` / `LandscapeMenu` / `SelectGridSizeDialog` → Show me: Grid Size / Settings).
- **Communication & Speech:** `sentence_bar_speak`, `offline_multilingual_speech`, `haptic_feedback_and_offline_test`, `animated_gif_and_voice` (`TtsBar` / `SpeechEngine` / `CardEditorDialog`).
- **Creative, Organization & Search:** `custom_cards_camera_photo`, `online_image_search_optional`, `folders_and_drag_breadcrumbs`, `categories_filter_and_create`, `multilingual_search`, `starter_card_pack`, `recycle_bin_recovery` (`CardEditorDialog` / `SmartImageSearchDialog` / `CardSearchPage` / `RecycleBinPage` → Show me: Search / Starter Pack / Recycle Bin).
- **Sharing, Backup & Protection:** `share_cards_and_folders`, `nearby_sharing_offline`, `import_destinations_vs_restore`, `local_backup_restore`, `google_drive_backup`, `caregiver_lock_and_pin_mode` (`SharePackageDialog` / `NearbyTransferDialog` / `ImportPackageDialog` / `BackupService` / `GoogleDriveBackupPage` / `CaregiverLockService` → Show me: Settings).
- **Intentionally Excluded:** `Reset Settings` (destructive action; left solely in `HomeDrawer` with explicit confirmation), developer/test flags, and unimplemented standalone video-player claims.
