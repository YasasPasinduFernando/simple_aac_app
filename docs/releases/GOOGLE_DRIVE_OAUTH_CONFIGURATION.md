# Google Drive Backup & OAuth Production Configuration

**Checkpoint Branch:** `feature/personal-drive-backup-restore`  
**Google Cloud Project:** `simple-aac-516720`  
**Last Updated:** 5 December 2026

## 1. Completed External Google Cloud Configuration
- **Google Drive API:** Enabled on project `simple-aac-516720`.
- **OAuth Publishing Status:** **In Production** (Google Brand Verification approved).
- **OAuth Scope:** `https://www.googleapis.com/auth/drive.appdata` (private `appDataFolder` only; no access to general user Drive files).
- **Android OAuth Clients Registered:**
  - Development package: `lk.yasas.simpleaac.dev`
  - Production package: `lk.yasas.simpleaac` (registered with Google Play App Signing SHA-1)
- **Public Website & Legal URLs (Verified `HTTP/2 200`, HTTPS enforced):**
  - Official Homepage: `https://simpleaac.yasaboy.com/`
  - Privacy Policy: `https://simpleaac.yasaboy.com/privacy.html`
  - Terms of Service: `https://simpleaac.yasaboy.com/terms.html`
- **Domain Verification:**
  - Google Search Console DNS-level Domain Property verified for `yasaboy.com` (via Cloudflare DNS).
  - GitHub Pages custom domain `simpleaac.yasaboy.com` connected to `YasasPasinduFernando/simple-aac-sri-lanka-privacy` with HTTPS enforced.

## 2. Verification Status
- **Normal Google Account Authorization & Physical-Device Backup/Restore:** Reported working by the developer during physical-device testing without test-user registration.
- **Automated Regression Suite:** `dart analyze lib test` passed with 0 issues; `flutter test --no-pub` passed (`+776`, `~6` skipped pre-existing skips).
- **Security Hygiene:** No OAuth client secrets, credential JSON files, access tokens, signing keystores, or personal backups are committed to the repository.
