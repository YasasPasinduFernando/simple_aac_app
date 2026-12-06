# Google Play Console Upload & Release Checklist — Simple AAC v2.0.0 (`2.0.0+19`)

## 1. Upload Artifact Verification (`versionCode: 19`)
- [x] **Branch:** `release/play-store-v2.0.0`
- [x] **AAB File:** `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Production-v19.aab`
- [x] **AAB Size:** `94,613,404` bytes (`90.2 MiB`)
- [x] **AAB SHA-256:** `07ca55015f50171ef5ee1f58ae4b2621b79047104a8b147bfb6f109d57773324`
- [x] **Package ID:** `lk.yasas.simpleaac` | **versionCode:** `19` | **versionName:** `2.0.0`
- [x] **Archived Previous Builds:** `archive-v2.0.0+17/` and `archive-v2.0.0+18/`
- [x] **Declared Features:** `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required.
- [x] **Release Notes:** `RELEASE_NOTES_EN_US.txt` (`478` characters inside `<en-US>...</en-US>`)

## 2. Manual Play Console & Cloud Console Gates Before Public Production Rollout
1. **Replace `versionCode: 18` with `versionCode: 19` in Internal Testing:**
   - Upload `SimpleAAC-v2.0.0-Production-v19.aab` (`versionCode: 19`) to **Internal testing** and confirm Play Console preserves support for all recovered devices (0 device losses vs `v1.1.6`).
2. **Verify Play App Signing SHA-1 & OAuth Consent Screen:**
   - In Play Console → **Setup → App signing**, copy the **App signing key certificate SHA-1**.
   - In Google Cloud Console → **APIs & Services → Credentials**, verify the Android OAuth client for `lk.yasas.simpleaac` includes that **App signing key SHA-1**, and **OAuth consent screen** is **In production**.
3. **Verify Live Play-Signed Upgrade (`16 → 19`) & Google Drive:**
   - On a device with **v1.1.6 (`versionCode: 16`)**, take a **local backup ZIP first**, then install the **Internal Testing** update (`16 → 19`), verify data preservation, and test Drive backup & restore.
4. **Approve Public Production Rollout:**
   - Only after steps 1–3 pass, manually approve the **Production** rollout in Google Play Console.
