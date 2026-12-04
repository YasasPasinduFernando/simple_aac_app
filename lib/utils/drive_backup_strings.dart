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
        'Google Drive උපස්ථය',
        'Google Drive காப்பு',
      );
  String get drawerSubtitle => _pick(
        'Back up or restore with your Google account',
        'ඔබේ Google ගිණුම සමඟ උපස්ථ හෝ ප්‍රතිසාධනය කරන්න',
        'உங்கள் Google கணக்கில் காப்பு அல்லது மீட்டெடுப்பு',
      );
  String get googleAccountLabel => _pick(
        'Google Account',
        'Google ගිණුම',
        'Google கணக்கு',
      );
  String get notConnected => _pick(
        'Not connected',
        'සම්බන්ධ කර නැත',
        'இணைக்கப்படவில்லை',
      );
  String get connectAccount => _pick(
        'Connect Google Account',
        'Google ගිණුම සම්බන්ධ කරන්න',
        'Google கணக்கை இணைக்கவும்',
      );
  String get changeAccount => _pick(
        'Switch Account',
        'ගිණුම මාරු කරන්න',
        'கணக்கை மாற்று',
      );
  String get disconnectAccount => _pick(
        'Disconnect Account',
        'ගිණුම විසන්ධි කරන්න',
        'கணக்கைத் துண்டிக்கவும்',
      );
  String get lastBackupLabel => _pick(
        'Last Cloud Backup',
        'අවසන් වලාකුළු උපස්ථය',
        'கடைசி மேகக் காப்பு',
      );
  String get noCloudBackupYet => _pick(
        'No backup found in Google Drive yet',
        'Google Drive හි තවම උපස්ථයක් නොමැත',
        'Google Drive இல் இன்னும் காப்பு இல்லை',
      );
  String get backUpNow => _pick(
        'Back Up Now',
        'දැන් උපස්ථ කරන්න',
        'இப்போது காப்பெடுக்கவும்',
      );
  String get restoreFromDrive => _pick(
        'Restore from Drive',
        'Drive වෙතින් ප්‍රතිසාධනය කරන්න',
        'Drive இலிருந்து மீட்டெடுக்கவும்',
      );
  String get refreshBackups => _pick(
        'Check for Backups',
        'උපස්ථ පරීක්ෂා කරන්න',
        'காப்புகளைச் சரிபார்',
      );
  String get cancel => _pick('Cancel', 'අවලංගු කරන්න', 'ரத்து செய்');
  String get retry => _pick('Retry', 'නැවත උත්සාහ කරන්න', 'மீண்டும் முயற்சி');
  String get done => _pick('Done', 'අවසන්', 'முடிந்தது');
  String get chooseBackupTitle => _pick(
        'Choose a Drive Backup',
        'Drive උපස්ථයක් තෝරන්න',
        'Drive காப்பைத் தேர்ந்தெடுக்கவும்',
      );
  String get privacyHeading => _pick(
        'Privacy & App Data Protection',
        'පෞද්ගලිකත්වය සහ දත්ත ආරක්ෂාව',
        'தனியுரிமை மற்றும் தரவுப் பாதுகாப்பு',
      );
  String get privacyBody => _pick(
        'Simple AAC stores backups in your personal Google Drive private app folder (appDataFolder). It cannot see your other Drive files. Security PINs and locks are never uploaded. Backups are transferred over HTTPS and protected by your Google account, but are not client-side password-encrypted.',
        'Simple AAC ඔබේ පෞද්ගලික Google Drive යෙදුම් ෆෝල්ඩරයේ (appDataFolder) උපස්ථ සුරකියි. එයට ඔබේ අනෙකුත් Drive ගොනු පෙනෙන්නේ නැත. ආරක්ෂක PIN කේත උඩුගත නොවේ. HTTPS හරහා ආරක්ෂිතව යවනු ලැබේ, නමුත් මුරපද-සංකේතනය කර නැත.',
        'Simple AAC உங்கள் தனிப்பட்ட Google Drive செயலி கோப்புறையில் (appDataFolder) காப்புகளைச் சேமிக்கிறது. பிற Drive கோப்புகளைப் பார்க்க முடியாது. PIN குறியீடுகள் பதிவேற்றப்படாது. HTTPS மூலம் பாதுகாக்கப்படுகிறது, ஆனால் கடவுச்சொல் குறியாக்கம் இல்லை.',
      );
}
