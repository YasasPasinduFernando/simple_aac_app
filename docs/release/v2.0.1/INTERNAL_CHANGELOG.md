# Simple AAC v2.0.1 (`2.0.1+20`) — Internal Changelog (vs v2.0.0+19)

## Caregiver Lock & Shared Authentication (`2.0.1+20`)
- **Eliminated Silent `1234` Fallback:** `CaregiverLockService` now tracks explicit modes (`none`, `screenLock`, `customPin`), removing silent fallback to `1234` and guiding users on unsecured devices to either open Android Security Settings (`ACTION_SECURITY_SETTINGS`) or create a 4-digit custom PIN.
- **Split Settings Row & Persistent Management:** Split the Caregiver Lock row in `HomeDrawer` into two independent `>= 48dp` targets: tapping the left label/subtitle/chevron opens `Manage Caregiver Lock` (reachable ON or OFF without toggling), while the right switch only requests enable/disable.
- **Reusable Responsive Numeric Keypad:** Added `CaregiverPinKeypadDialog` (portrait stacked + landscape split layout, masked indicators, `Clear`, `Backspace`, `Forgot PIN?`, 5-attempt throttling, zero `TextField`/Android IME, EN/SI/TA localization).
- **Salted Verifier & Legacy Migration:** Custom PINs are stored as salted iterated SHA-256 hashes (`package:crypto`), legacy `pref_caregiver_fallback_pin` is hashed and removed, and unambiguous legacy `1234` fallback users see a one-time replacement notice.
- **Forgotten PIN Recovery:** Added explicit device-credential recovery (`Forgot PIN?`) that requires native OS authentication and never auto-executes the previously blocked action.
