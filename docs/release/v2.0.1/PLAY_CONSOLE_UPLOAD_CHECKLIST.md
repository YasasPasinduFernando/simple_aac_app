# Google Play Console Upload & Release Checklist — Simple AAC v2.0.1 (`2.0.1+20`)

## 1. Upload Artifact Verification (`versionCode: 20`)
- [x] **Branch:** `release/play-store-v2.0.0`
- [x] **AAB File:** `/home/yasas/Desktop/SimpleAAC-v2.0.1-Release/SimpleAAC-v2.0.1-Production-v20.aab`
- [x] **AAB Size:** `94,820,106` bytes (`90.4 MiB`)
- [x] **AAB SHA-256:** `817a30187183ee74b66d94fcccba73c3585a9bab496f83f81995b54e8e38cf3e`
- [x] **Package ID:** `lk.yasas.simpleaac` | **versionCode:** `20` | **versionName:** `2.0.1`
- [x] **Declared Features:** `bluetooth`, `wifi`, `location`, `camera`, `camera.autofocus` all `required="false"`; only `faketouch` & `microphone` required.

## 2. Manual Play Console & Cloud Console Gates Before Public Production Rollout
1. **Upload `SimpleAAC-v2.0.1-Production-v20.aab` (`versionCode: 20`) to Internal Testing.**
2. **Verify Play App Signing SHA-1 & OAuth Consent Screen ("In production")** in Google Cloud Console for `lk.yasas.simpleaac`.
3. **Verify Live Play-Signed Upgrade (`16/19 → 20`) & Google Drive backup/restore** on Internal Testing.
4. **Promote to Production** only after Internal Testing gates pass.
