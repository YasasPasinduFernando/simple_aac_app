# Google Play Console Upload & Release Checklist — Simple AAC v2.0.0 (`2.0.0+18`)

## 1. Upload Artifact Verification (`versionCode: 18`)
- [x] **Branch:** `release/play-store-v2.0.0`
- [x] **AAB File:** `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Production.aab`
- [x] **AAB Size:** `94,605,826` bytes (`90.2 MiB`)
- [x] **AAB SHA-256:** `4ee57b811b1496973cfc32ed3a8a1a2b159fffd82c43954211a9cc0ebb7f9fec`
- [x] **Package ID:** `lk.yasas.simpleaac` | **versionCode:** `18` | **versionName:** `2.0.0`
- [x] **Archived `versionCode: 17`:** Moved to `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/archive-v2.0.0+17/`
- [x] **Declared Features:** `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required.
- [x] **Release Notes:** `RELEASE_NOTES_EN_US.txt` (`478` characters inside `<en-US>...</en-US>`)

## 2. Manual Play Console & Cloud Console Gates Before Public Production Rollout
1. **Upload `versionCode: 18` to Internal Testing (Not Production):**
   - Upload `SimpleAAC-v2.0.0-Production.aab` (`versionCode: 18`) to **Internal testing** and confirm Play Console restores support for the **17 previously excluded devices** (2 phones, 15 tablets).
2. **Verify Play App Signing SHA-1 & OAuth Consent Screen:**
   - In Play Console → **Setup → App signing**, copy the **App signing key certificate SHA-1**.
   - In Google Cloud Console → **APIs & Services → Credentials**, verify the Android OAuth client for `lk.yasas.simpleaac` includes that **App signing key SHA-1**.
   - In Google Cloud Console → **OAuth consent screen**, verify **Publishing status = In production** and scope `.../auth/drive.appdata` is enabled.
3. **Verify Live Play-Signed Upgrade (`16 → 18`) & Google Drive:**
   - On a device with **v1.1.6 (`versionCode: 16`)**, take a **local backup ZIP first**, then install the **Internal Testing** update (`16 → 18`).
   - Confirm all cards, folders, media, visibility, grid/orientation/language settings, Caregiver PIN, and personalized colors survive, and test Drive account selection, switching, backup, and restore.
4. **Promote to Production:**
   - Only after steps 1–3 pass, manually approve the **Production** rollout in Google Play Console.
