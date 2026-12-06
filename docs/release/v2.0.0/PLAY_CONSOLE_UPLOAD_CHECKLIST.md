# Google Play Console Upload & Release Checklist — Simple AAC v2.0.0

## 1. Upload Artifact Verification
- [x] **Branch:** `release/play-store-v2.0.0`
- [x] **AAB File:** `/home/yasas/Desktop/SimpleAAC-v2.0.0-Release/SimpleAAC-v2.0.0-Production.aab`
- [x] **AAB SHA-256:** `09179b723bd33e79793d097a8604f08fcc38701d8792075bc5040ef5b3ada165`
- [x] **Package ID:** `lk.yasas.simpleaac` | **versionCode:** `17` | **versionName:** `2.0.0`
- [x] **Release Notes:** `RELEASE_NOTES_EN_US.txt` (`478` characters inside `<en-US>...</en-US>`)
- [x] **Privacy Policy URL:** `https://simpleaac.yasaboy.com/privacy.html` (HTTP 200 verified)

## 2. Google Play Console & Google Cloud OAuth Gates (Manual Steps Before Production Rollout)
1. **Confirm Version History:** Verify published production version is `1.1.6` (`versionCode: 16`) so `17 > 16`.
2. **Verify Play App Signing SHA-1:**
   - In Play Console → **Test and release → Setup → App signing**, copy the **App signing key certificate SHA-1** (distinct from Upload Key SHA-1 `DD:25:A7:A1:E5:CE:56:2F:86:0D:91:23:27:6A:61:DA:61:0C:A0:63`).
   - In Google Cloud Console → **APIs & Services → Credentials**, ensure an **Android OAuth 2.0 Client ID** exists for package `lk.yasas.simpleaac` with that exact **App signing key SHA-1**.
3. **Verify OAuth Consent Screen:**
   - In Google Cloud Console → **Google Auth platform / OAuth consent screen**, confirm **Publishing status = In production** (not "Testing", otherwise non-test users receive `403 access_denied`) and scope `.../auth/drive.appdata` is enabled.
4. **Upload to Internal Testing Track First (Do NOT publish directly to Production):**
   - Upload `SimpleAAC-v2.0.0-Production.aab` to **Internal testing** and install via the Play Store opt-in link on a device that already has **v1.1.6 (`versionCode: 16`)** with real/test cards, folders, media, PIN, and settings.
   - **Before updating:** Take a local backup ZIP from `v1.1.6` first.
5. **Verify Live on Play Internal Testing Build:**
   - Confirm in-place upgrade `16 → 17` preserves all cards, nested folders, images/GIFs/recordings, visible-cards preferences, grid/orientation/language settings, Caregiver PIN, and personalized colors.
   - Test Google Drive account selection, account switching, backup upload to `appDataFolder`, and restore on a test device/account.
6. **Complete Galaxy A34 Interactive & Release-Mode Checks:**
   - Unlock/unpin Galaxy A34, verify the 19 interactive UI/import/TTS/Keep-Screen-On flows on DEV APK, and run `app-release.apk` startup/PSS/frame-timing checks on a dedicated test device.
7. **Approve Public Production Rollout:**
   - Only after all steps above pass, manually promote the Internal Testing release to **Production** in Play Console.
