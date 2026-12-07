# Security, OAuth & Privacy Report — Simple AAC v2.0.1 (`2.0.1+20`)

## 1. Caregiver Lock Security & API 24–36 Compatibility (`2.0.1+20`)
- **Scoped Pinned Board Auto-Dismiss:** `autoDismissOnInactivity: true` applies exclusively to `Unlock Board` (`HomePage._handleTogglePin`), dismissing as a cancellation (`false`) after 4s of inactivity or outside tap while keeping the board pinned, preserving Caregiver Lock, and preserving any active 30s cooldown or failed-attempt count. Edit Mode, Backup, Restore, Management, and PIN setup/change remain strictly non-auto-dismissing.
- **Removed Silent `1234` Fallback & Salted Verifier:** Custom PINs are hashed with a random 16-byte salt and 6,000 SHA-256 rounds (`package:crypto`) using constant-time comparison; plaintext `pref_caregiver_fallback_pin` is migrated and removed on `init()`.
- **Persistent 30-Second Attempt Throttling:** 5 consecutive wrong PIN entries trigger a 30-second cooldown persisted in `SharedPreferences`, disabling keypad input while keeping `Cancel` and `Forgot PIN?` accessible.
- **No Credential Logging or IME Leak:** Custom PINs use `CaregiverPinKeypadDialog` with no `TextField` / Android keyboard, and `Semantics` announce only masked digit counts.
- **Duplicate Submission & Race Guard:** Synchronous `_submitting` lock on the 4th digit disables keypad and cancel inputs during async verification and cancels inactivity timers while verification is in flight.
- **Explicit Low-Assurance Recovery:** `Forgot PIN?` requires native OS screen-lock authentication (`KeyguardManager`) before resetting the app PIN, never resets on `isDeviceSecure()` alone, and never auto-executes blocked actions.
- **API 24–36 OEM & System UI Hardening (`MainActivity.kt` & `values*/styles.xml`):** `try/catch` guards around `createConfirmDeviceCredentialIntent` + `startActivityForResult`, OEM security settings fallback chain, `WindowCompat.setDecorFitsSystemWindows(window, false)`, and API-appropriate navigation bar contrast styles.

## 2. Signing Identities & Manifest (`2.0.1+20`)
- **Production AAB (`lk.yasas.simpleaac`, `versionCode: 20`):** Upload Key SHA-1 `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`.
- **DEV APK (`lk.yasas.simpleaac.dev`, `versionCode: 20`):** Debug Key SHA-1 `22:E7:7B:72:2F:B0:6B:A5:F2:53:D0:6D:42:B7:B8:84:DF:AC:8A:59`.
- **Manifest:** `minSdkVersion=24`, `targetSdkVersion=36`; preserves `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` as `android:required="false"`, removes broad storage/media permissions, and preserves `https://simpleaac.yasaboy.com/privacy.html` (HTTP 200).
