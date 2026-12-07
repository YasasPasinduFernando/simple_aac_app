# Simple AAC v2.0.1 (`2.0.1+20`) — Internal Changelog (vs v2.0.0+19)

## Version Display & Android System Navigation Bar Fixes (`2.0.1+20`)
- **Unified Runtime App Version (`AppVersion`):** Added `getAppInfo` on `aac_orientation` in `MainActivity.kt` reading `PackageManager` (`versionName`, `PackageInfoCompat.getLongVersionCode`, `Build.VERSION.SDK_INT`) with zero new dependencies. Replaced stale hardcoded `1.1.0` / `2.0.1` strings in `HomeDrawer` (`About Simple AAC` row & header badge), `HomePage` (`About Simple AAC` dialog), `CardPackageService`, `NetworkPolicyService`, and `OpenverseSearchProvider` while preserving backup/package `formatVersion`.
- **Android Navigation Bar Contrast & Fullscreen Restoration (API 24–36):**
  - Fixed `values-night/styles.xml` and `values-night-v31/styles.xml` (previously inheriting `Theme.Light.NoTitleBar` with `#EAF6FF` nav bar and `windowLightNavigationBar=true`) to use dark `#111418` and light icons.
  - Added `values-v27/styles.xml` for Light mode API 27+ while keeping a dark `#111418` nav bar fallback in `values/styles.xml` and `UiModeHelper.buildOverlayStyle` for Android 7.0–8.0 (API 24–26) where dark nav icons are unsupported.
  - Updated `UiModeHelper.applySystemUi` + `HomeAppBar.systemOverlayStyle` + root `AnnotatedRegion<SystemUiOverlayStyle>` + `WidgetsBindingObserver.didChangeAppLifecycleState` in `HomePage` so Light, Dark, Custom themes, Settings drawer, and disabling Full Screen Mode all restore readable navigation bar icons with `systemNavigationBarContrastEnforced: false`.

## Caregiver Lock & Shared Authentication (`2.0.1+20`)
- **Eliminated Silent `1234` Fallback:** `CaregiverLockService` tracks explicit modes (`none`, `screenLock`, `customPin`) and guides unsecured-device users to Android Security Settings or custom 4-digit PIN setup.
- **Native-Style Auto-PIN Keypad & Incorrect Feedback:** 4-digit PIN entry/creation/confirmation auto-verifies/advances on the 4th digit (preserving submit button for legacy PIN lengths), with synchronous `_submitting` race locking, 300 ms horizontal indicator shake (respecting `disableAnimations`), error-color highlight, reserved fixed-height error slot, and `HapticFeedback.heavyImpact()`.
- **Recommended Option Ordering, Split Row & API 24–36 Hardening:** `"Create caregiver PIN"` (`Recommended`) first, `"Use phone screen lock"` optional second; split `Manage` and `Toggle` targets; salted iterated SHA-256 verifier; `Forgot PIN?` OS-auth recovery; and `MainActivity.kt` OEM fallback handling.
