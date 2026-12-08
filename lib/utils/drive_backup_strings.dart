/// Localized caregiver-friendly strings (EN/SI/TA) for Google Drive Backup & Restore.
class DriveBackupStrings {
  final String language;

  const DriveBackupStrings(this.language);

  String _pick(String en, String si, String ta) {
    if (language == 'si') return si;
    if (language == 'ta') return ta;
    return en;
  }

  String get pageTitle => _pick(
        'Google Drive Backup',
        'Google Drive Backup',
        'Google Drive Backup',
      );
  String get drawerSubtitle => _pick(
        'Back up or restore with your Google account',
        'ඔයාගේ Google Account එකෙන් Backup හෝ Restore කරන්න',
        'உங்கள் Google Account மூலம் Backup அல்லது Restore செய்யவும்',
      );
  String get googleAccountLabel => _pick(
        'Google Account',
        'Google Account එක',
        'Google Account',
      );
  String get notConnected => _pick(
        'Not connected',
        'Connect කර නැත',
        'Connect செய்யப்படவில்லை',
      );
  String get connectAccount => _pick(
        'Connect Google Account',
        'Google Account එක Connect කරන්න',
        'Google Account Connect செய்யவும்',
      );
  String get changeAccount => _pick(
        'Switch Account',
        'Account එක මාරු කරන්න',
        'Account-ஐ மாற்றவும்',
      );
  String get disconnectAccount => _pick(
        'Disconnect Account',
        'Account එක Disconnect කරන්න',
        'Account-ஐ Disconnect செய்யவும்',
      );
  String get lastBackupLabel => _pick(
        'Last Cloud Backup',
        'අවසන් Cloud Backup එක',
        'கடைசி Cloud Backup',
      );
  String get noCloudBackupYet => _pick(
        'No backup found in Google Drive yet',
        'Google Drive එකේ තවම Backup එකක් නැහැ',
        'Google Drive-இல் இன்னும் Backup இல்லை',
      );
  String get backUpNow => _pick(
        'Back Up Now',
        'දැන් Backup එකක් ගන්න',
        'இப்போது Backup எடுக்க',
      );
  String get restoreFromDrive => _pick(
        'Restore from Drive',
        'Drive එකෙන් Restore කරන්න',
        'Drive-இலிருந்து Restore செய்ய',
      );
  String get refreshBackups => _pick(
        'Check for Backups',
        'Backups පරීක්ෂා කරන්න',
        'Backups-ஐச் சரிபார்',
      );
  String get cancel => _pick('Cancel', 'අවලංගු කරන්න', 'ரத்து செய்');
  String get retry => _pick('Retry', 'නැවත උත්සාහ කරන්න', 'மீண்டும் முயற்சி');
  String get done => _pick('Done', 'හරි', 'முடிந்தது');
  String get chooseBackupTitle => _pick(
        'Choose a Drive Backup',
        'Drive Backup එකක් තෝරන්න',
        'Drive Backup ஒன்றைத் தேர்ந்தெடுக்கவும்',
      );
  String get privacyHeading => _pick(
        'Privacy & App Data Protection',
        'පෞද්ගලිකත්වය සහ දත්ත ආරක්ෂාව',
        'தனியுரிமை மற்றும் தரவுப் பாதுகாப்பு',
      );
  String get privacyBody => _pick(
        'Simple AAC stores backups in your personal Google Drive private app folder (appDataFolder). It cannot see your other Drive files. Security PINs and locks are never uploaded. Backups are transferred over HTTPS and protected by your Google account, but are not client-side password-encrypted.',
        'Simple AAC ඔයාගේ පෞද්ගලික Google Drive app folder එකේ (appDataFolder) Backups Save කරයි. එයට ඔයාගේ අනෙක් Drive Files පෙනෙන්නේ නැත. ආරක්ෂක PIN කේත Upload නොවේ. HTTPS හරහා ආරක්ෂිතව යවන අතර ඔයාගේ Google Account එකෙන් ආරක්ෂා වේ, නමුත් Password-encrypted නොවේ.',
        'Simple AAC உங்கள் தனிப்பட்ட Google Drive app folder-இல் (appDataFolder) Backups-ஐ Save செய்கிறது. மற்ற Drive Files-ஐப் பார்க்க முடியாது. PIN குறியீடுகள் Upload ஆகாது. HTTPS மூலம் பாதுகாப்பாக அனுப்பப்படும், ஆனால் Password-encrypted அல்ல.',
      );
}
