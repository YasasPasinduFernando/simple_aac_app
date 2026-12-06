# Security, OAuth & Privacy Report — Simple AAC v2.0.0

## 1. Signing Identities & Certificate Separation (Verified via `apksigner` / `keytool`)
| Build / Track | Package ID | Signer Identity | SHA-1 Fingerprint |
|---|---|---|---|
| **DEV (`profile` / `debug`)** | `lk.yasas.simpleaac.dev` | `C=US, O=Android, CN=Android Debug` | `22:E7:7B:72:2F:B0:6B:A5:F2:53:D0:6D:42:B7:B8:84:DF:AC:8A:59` |
| **Upload Key (Local Release APK & AAB)** | `lk.yasas.simpleaac` | `CN=yasas, OU=simple aac, O=simpleaac, L=hikkaduwa, ST=galle, C=sl` | `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63` |
| **Google Play Distribution (Play App Signing)** | `lk.yasas.simpleaac` | Managed by Google Play Console | *Verify in Play Console → Setup → App signing* |

> **Important:** Google Play re-signs the AAB with the **Play App Signing certificate**. The **Play App Signing certificate SHA-1** (not only the upload-key SHA-1) must be registered in the Google Cloud Console Android OAuth Client for `lk.yasas.simpleaac`.

## 2. Google Drive OAuth & Data Minimization (`GoogleDriveBackupManager.kt`)
- **Minimal Scope:** Uses `https://www.googleapis.com/auth/drive.appdata` (`appDataFolder` only; cannot access user's general Drive files).
- **Auth Flow:** Uses `AccountManager.newChooseAccountIntent` + Google Play Services `Identity.getAuthorizationClient(activity)`.
- **Token Hygiene:** Access tokens are never logged or sent across Flutter `MethodChannel`.
- **Disconnect:** Revokes token via `https://oauth2.googleapis.com/revoke` (best-effort) and clears local link.
- **Security Exclusion:** Caregiver PINs and locks are never uploaded to Google Drive.
- **Error Handling:** Cleanly maps cancellation (`CANCELLED`), network errors (`NETWORK_UNAVAILABLE`), expired auth (`AUTH_EXPIRED`), and missing OAuth client (`OAUTH_NOT_CONFIGURED`, status `10`/`12500`).

## 3. Permissions & Archive Security (`AndroidManifest.xml` & `BackupService`)
- **Play Policy Compliance:** Explicitly removes `READ_EXTERNAL_STORAGE`, `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, and `READ_MEDIA_VISUAL_USER_SELECTED` via `tools:node="remove"`.
- **Nearby Permissions:** `NEARBY_WIFI_DEVICES` (API 33+) and `BLUETOOTH_SCAN` (API 31+) include `android:usesPermissionFlags="neverForLocation"`.
- **Archive Defenses:** ZIP bomb compression-ratio limit, path-traversal blocking, duplicate-entry rejection, and Caregiver Lock gating on external imports verified in `77/77` focused tests.
- **Privacy Policy:** `https://simpleaac.yasaboy.com/privacy.html` verified returning `HTTP/2 200`.

## 4. Open Live Verification Item
- **Google Cloud OAuth Publishing Status & Play-Signed Auth:** **NOT TESTED** — verify OAuth consent screen is **"In production"** (not "Testing") and test Drive backup/restore on the Play Internal Testing build.
