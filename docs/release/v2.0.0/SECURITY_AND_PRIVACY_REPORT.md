# Security, OAuth & Privacy Report — Simple AAC v2.0.0 (`2.0.0+19`)

## 1. Signing Identities & Certificate Separation
| Build / Track | Package ID | Signer Identity | SHA-1 Fingerprint |
|---|---|---|---|
| **DEV (`release`-mode `.dev` v19)** | `lk.yasas.simpleaac.dev` | `C=US, O=Android, CN=Android Debug` | `22:E7:7B:72:2F:B0:6B:A5:F2:53:D0:6D:42:B7:B8:84:DF:AC:8A:59` |
| **Upload Key (Production AAB v19)** | `lk.yasas.simpleaac` | `CN=yasas, OU=simple aac, O=simpleaac, L=hikkaduwa, ST=galle, C=sl` | `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63` |
| **Google Play Distribution (Play App Signing)** | `lk.yasas.simpleaac` | Managed by Google Play Console | *Verify in Play Console → Setup → App signing* |

## 2. Manifest, Permissions & Hardware Compatibility (`2.0.0+19`)
- `AndroidManifest.xml` preserves all Nearby Sharing, Camera, Microphone, and Internet permissions while declaring `bluetooth`, `wifi`, `location`, `camera`, and `camera.autofocus` as `android:required="false"`.
- Broad storage/media permissions remain removed (`tools:node="remove"`), `NEARBY_WIFI_DEVICES`/`BLUETOOTH_SCAN` include `neverForLocation`, access tokens are never logged, Caregiver PINs are excluded from Drive backups, and `https://simpleaac.yasaboy.com/privacy.html` returns HTTP 200.

## 3. Open Live Gate
- **Google Cloud OAuth Publishing Status & Play-Signed Auth:** **NOT TESTED** — verify Play App Signing SHA-1 is registered for `lk.yasas.simpleaac`, confirm OAuth consent screen is **"In production"**, and test on Play Internal Testing.
