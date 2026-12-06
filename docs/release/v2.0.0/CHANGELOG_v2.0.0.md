# Simple AAC v2.0.0 (`2.0.0+19`) — Complete Internal Changelog (vs v1.1.6 `f40a6c6`)

## Release Compatibility & Stability Updates (`+18` / `+19`)
- **Device Compatibility Recovery (`+18`):** Explicitly declared `android.hardware.bluetooth`, `android.hardware.wifi`, and `android.hardware.location` as `android:required="false"` in `AndroidManifest.xml`, preserving all Nearby Sharing permissions and recovering all 17 previously excluded Play Console device models.
- **Nearby Sharing Rescan Flicker Fix (`+19`):** Updated `NearbyTransferDialog` (`lib/widgets/nearby_transfer_dialog.dart`) with in-place rescanning (`preserveDiscoveringUi: true`), `_isRescanning` duplicate-tap guard, and `_scanEpoch` cancellation/dispose guards so **Scan again** keeps **Devices nearby** visible without flashing `"Checking device readiness..."`.
- **App Lifecycle Audit (`+19`):** Verified via `dumpsys activity exit-info` that the single observed background restart was normal Android `LOW_MEMORY` reclamation (`importance=400`), with zero crashes and preserved normal pause/resume state.

## Backup, Restore & Cloud Sync
- **Personal Google Drive Backup & Restore:** Private `appDataFolder` REST v3 backup/restore (`GoogleDriveBackupManager.kt`, `GoogleDriveBackupService`, `GoogleDriveBackupPage`), Google account selection/switching, and disconnection.
- **Streaming Local Backup & Safety Snapshots:** Bounded streaming ZIP creation & extraction (`3d7cdc7`, `a2048fc`), pre-restore safety snapshots, transactional rollback (`f999dea`), and legacy backup compatibility.

## Sharing & External File Import
- **Nearby Sharing:** Offline Android P2P transfer of cards, folders, and full backups via Nearby Connections (`NearbySharingManager.kt`, `NearbyTransferDialog`).
- **WhatsApp & Document Sharing:** File-only `ACTION_SEND` with `ClipData` and `application/zip` MIME type (`3ebee70`), standard `.simpleaac.zip` / `.zip` export defaults, and `.sacc` backward compatibility (`ef6a71e`).
- **Android Open With / Share-to-Simple-AAC:** Native cold-start and warm-start external import delivery (`ExternalImportHandler.kt`, `ExternalImportPage`) with managed `Imports` folder reuse (`da0d979`) and duplicate card ID prevention/repair (`f3f348c`).
- **Manual Picker & Unsupported-File ANR Fix:** Early 4-byte ZIP magic-byte & size validation on background `ioExecutor` (`65a007d`), resolution of `REQUEST_CODE_PICK_ARCHIVE` (`9489`) vs `REQUEST_CODE_CHOOSE_ACCOUNT` (`9487`) collision (`9ba8ce9`), and reliable unsupported-file retry flow.

## Layout, Navigation & Card Editing
- **Portrait & Landscape Grid Responsiveness:** Adaptive landscape grid height (`f7ed5f1`), square `1:1` portrait 1-column cards (`9ba8ce9`), and gentle automatic card-row alignment after scrolling stops (`e2223d1`).
- **Hideable Landscape Navigation Panel:** Hide/reveal sidebar with swipe-to-reveal handle (`82e42b7`).
- **Keep Screen On:** Native `WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON` control (`610af76`) synchronized between Settings (`HomeDrawer`) and the landscape sidebar (`LandscapeMenu`), respecting Pinned Child Mode.
- **Responsive Dialogs & Scrollbars:** `ResponsiveScrollDialog` + visible draggable `DialogScrollbar` across Settings, Grid Size, Colour Pickers, Personalize, Google Drive Backup, Recycle Bin, External Import, Card Search, and `Convert to Folder & Add?` (`8f019cf`, `4a3f7e0`, `9e25eca`, `ca21984`, `9ba8ce9`).
- **Move Up & Drag Guidance:** Accurate destination parent name in Move Up notifications, optional `View` action preserving Edit Mode/Undo, empty-folder transition `RangeError` guard (`9ba8ce9`), and session-limited, non-overlapping drag breadcrumb hint with Close (`X`) (`1915433`).

## Discovery, Search & Accessibility
- **Optional Offline Feature Tips:** 28-tip localized EN/SI/TA catalogue (`FeatureTipsService`, `FeatureTipsDialog`), 1 tip per fresh session, persistent `Show tips on startup` checkbox, Settings toggle & manual browser, and Caregiver Lock–aware `Show me` navigation (`dfdc3e8`, `3ef6758`, `610af76`).
- **Dense-Grid Readability Suggestion:** Compact dismissible banner suggesting labels below images when `gridColumns >= 4` and overlay labels are enabled (`40f10a5`).
- **Multilingual Search:** Improved EN/SI/TA search across nested folders and landscape keyboard stability (`d12804b`).
- **Memory & Media Safety:** Bounded media memory usage, temporary-file cleanup (`1c11430`), and zero new dependencies or permissions.
