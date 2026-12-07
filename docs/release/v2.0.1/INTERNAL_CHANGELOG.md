# Simple AAC v2.0.1 (`2.0.1+20`) — Internal Changelog (vs v2.0.0+19)

## Caregiver PIN 30s Live Cooldown & Disabled Keypad (`2.0.1+20`)
- **30-Second Persistent Cooldown:** Increased failed-PIN cooldown from 15s to 30s after 5 incorrect attempts and persisted cooldown/attempt state in `SharedPreferences` so closing the dialog, rotating, backgrounding, or restarting the app cannot bypass the cooldown.
- **Live 1-Second Countdown & Theme-Aware Disabled Keypad:** `CaregiverPinKeypadDialog` displays a live 1s countdown, disables all digit keys, `Clear`, and `Backspace` with theme-aware disabled colors during cooldown, keeps `Cancel` and `Forgot PIN?` accessible, restores keypad availability automatically on expiration, and safely disposes timers/observers.

## Version Display & Android System Navigation Bar Fixes (`2.0.1+20`)
- **Unified Runtime App Version (`AppVersion`):** `MainActivity.kt` (`getAppInfo` via `PackageManager`) synchronizes `HomeDrawer`, `HomePage` (`About Simple AAC` dialog), `CardPackageService`, `NetworkPolicyService`, and `OpenverseSearchProvider` with zero new dependencies.
- **Android Navigation Bar Contrast & Fullscreen Restoration (API 24–36):** Fixed `values-night/styles.xml` and `values-night-v31/styles.xml`, added `values-v27/styles.xml` and API 24–26 dark-bar fallback, added `WindowCompat.setDecorFitsSystemWindows(window, false)`, and wired `UiModeHelper.buildOverlayStyle` + `AnnotatedRegion<SystemUiOverlayStyle>` + `HomeAppBar.systemOverlayStyle` + `AppLifecycleState.resumed` restoration.

## Caregiver Lock & Shared Authentication (`2.0.1+20`)
- **Eliminated Silent `1234` Fallback, Auto-PIN Keypad & Shake Feedback:** Explicit auth modes (`none`, `screenLock`, `customPin`), automatic 4-digit PIN verification/advancement, synchronous `_submitting` race lock, 300 ms horizontal indicator shake (respecting `disableAnimations`), `"Create caregiver PIN"` (`Recommended`) first-option ordering, split `Manage`/`Toggle` targets, salted iterated SHA-256 verifier, `Forgot PIN?` recovery, and API 24–36 OEM hardening.
