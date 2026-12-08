/// Localized caregiver-friendly strings (EN/SI/TA) for Nearby Sharing,
/// readiness checks, error recovery, and import destination selection.
class NearbySharingStrings {
  final String language;

  const NearbySharingStrings(this.language);

  String _pick(String en, String si, String ta) {
    if (language == 'si') return si;
    if (language == 'ta') return ta;
    return en;
  }

  String get shareNearbyTitle => _pick('Share Nearby', 'ළඟ Device එකකට Share කරන්න', 'அருகில் Share செய்யவும்');
  String get receiveNearbyTitle => _pick('Receive Nearby', 'ළඟ Device එකකින් ගන්න', 'அருகில் பெறவும்');
  String get shareViaOtherApps => _pick('Share via Other Apps', 'වෙනත් Apps හරහා Share කරන්න', 'பிற Apps வழியாக Share செய்யவும்');
  String get saveAsFile => _pick('Save as File', 'File එකක් ලෙස Save කරන්න', 'File ஆக Save செய்யவும்');
  String get cancel => _pick('Cancel', 'අවලංගු කරන්න', 'ரத்து செய்');
  String get done => _pick('Done', 'හරි', 'முடிந்தது');
  String get back => _pick('Back', 'ආපසු', 'பின்னால்');
  String get continueLabel => _pick('Continue', 'ඉදිරියට යන්න', 'தொடரவும்');
  String get retry => _pick('Retry', 'ආයෙත් උත්සාහ කරන්න', 'மீண்டும் முயற்சி');
  String get scanAgain => _pick('Scan again', 'ආයෙත් Scan කරන්න', 'மீண்டும் Scan செய்ய');
  String get checkSettings => _pick('Check my settings', 'Settings පරීක්ෂා කරන්න', 'Settings-ஐச் சரிபார்');
  String get useFileSharingInstead => _pick('Use file sharing instead', 'ඒ වෙනුවට File Sharing භාවිතා කරන්න', 'பதிலாக File Sharing-ஐப் பயன்படுத்து');
  String get stopReceiving => _pick('Stop receiving', 'ලබාගැනීම නවත්වන්න', 'பெறுவதை நிறுத்து');

  // Setup & readiness
  String get setupStepEyebrow => _pick('STEP 1 · GET READY', 'පියවර 1 · සූදානම් වන්න', 'படி 1 · தயாராகுங்கள்');
  String get setupTitle => _pick('Check your connection', 'Connection එක පරීක්ෂා කරන්න', 'உங்கள் Connection-ஐச் சரிபார்க்கவும்');
  String get setupSubtitle => _pick(
        'Enable only what this Android version requires.',
        'මෙම Android සංස්කරණයට අවශ්‍ය දේ පමණක් On කරන්න.',
        'இந்த Android பதிப்பிற்குத் தேவையானவற்றை மட்டும் On செய்யவும்.',
      );
  String get setupFooterNote => _pick(
        'Internet and a shared router are not required. Location is shown only when the platform requires it.',
        'Internet හෝ Router එකක් අවශ්‍ය නැත. Location පෙන්වන්නේ Android වලට අවශ්‍ය නම් පමණි.',
        'Internet அல்லது Router தேவையில்லை. Android தேவைப்படும்போது மட்டுமே Location காட்டப்படும்.',
      );
  String get bluetoothLabel => _pick('Bluetooth', 'Bluetooth', 'Bluetooth');
  String get wifiLabel => _pick('Wi-Fi', 'Wi-Fi', 'Wi-Fi');
  String get locationLabel => _pick('Location', 'Location', 'Location');
  String get permissionsLabel => _pick('Required permissions', 'අවශ්‍ය Permissions', 'தேவையான Permissions');
  String get gmsLabel => _pick('Google Play Services', 'Google Play Services', 'Google Play Services');
  String get readyLabel => _pick('Ready', 'සූදානම්', 'தயார்');
  String get allowedLabel => _pick('Allowed', 'අවසර දී ඇත', 'அனுமதிக்கப்பட்டது');
  String get turnOnLabel => _pick('Turn on', 'On කරන්න', 'On செய்ய');
  String get enableLabel => _pick('Enable', 'On කරන්න', 'On செய்ய');
  String get allowLabel => _pick('Allow', 'අවසර දෙන්න', 'அனுமதி');
  String get openSettingsLabel => _pick('Open Settings', 'Settings විවෘත කරන්න', 'Settings-ஐத் திற');
  String get requiredOnThisPhone => _pick('Required on this phone', 'මෙම Phone එකේ අවශ්‍යයි', 'இந்த Phone-இல் தேவை');
  String get actionNeeded => _pick('Action needed', 'පරීක්ෂා කරන්න', 'நடவடிக்கை தேவை');
  String get unavailableLabel => _pick('Unavailable', 'නැත', 'கிடைக்கவில்லை');

  // Discovery & advertising
  String get findDevicesEyebrow => _pick('STEP 2 · CHOOSE DEVICE', 'පියවර 2 · Device එක තෝරන්න', 'படி 2 · Device-ஐத் தேர்ந்தெடு');
  String get devicesNearbyTitle => _pick('Devices nearby', 'ළඟ තියෙන Devices', 'அருகிலுள்ள Devices');
  String get devicesNearbySubtitle => _pick(
        'Ask the other person to open Receive Nearby.',
        'අනෙක් කෙනාට Receive Nearby විවෘත කරන්න කියන්න.',
        'மற்றவரிடம் Receive Nearby-ஐத் திறக்கச் சொல்லுங்கள்.',
      );
  String get availableReceivers => _pick('Available receivers', 'ළඟ තියෙන Devices', 'கிடைக்கும் Devices');
  String get readyToReceiveSubtitle => _pick('Ready to receive', 'ලබාගැනීමට සූදානම්', 'பெறத் தயாராக உள்ளது');
  String get readyToReceiveTitle => _pick('Ready to receive', 'ලබාගැනීමට සූදානම්', 'பெறத் தயாராக உள்ளது');
  String get readyToReceiveHint => _pick(
        'Keep this screen open while the other phone connects.',
        'අනෙක් Phone එක Connect වෙනකල් මේ Screen එක විවෘතව තබන්න.',
        'மற்ற Phone Connect ஆகும் வரை இந்த Screen-ஐத் திறந்தே வைத்திருக்கவும்.',
      );
  String get yourVisibleName => _pick('Your visible name', 'පෙනෙන Device නම', 'உங்கள் தெரியும் பெயர்');
  String get waitingForSender => _pick('Waiting for sender', 'යවන කෙනා එනකල් බලා සිටී', 'அனுப்புநருக்காகக் காத்திருக்கிறது');
  String get noDevicesFoundTitle => _pick('No devices found', 'Devices හමු වුණේ නැහැ', 'Devices எதுவும் கிடைக்கவில்லை');
  String get noDevicesFoundSubtitle => _pick(
        'We did not find a receiver during this scan.',
        'මෙම Scan එකේදී Device එකක් හමු වුණේ නැහැ.',
        'இந்த Scan-இல் பெறும் Device எதுவும் கிடைக்கவில்லை.',
      );

  // Verification & offer
  String get verifyEyebrow => _pick('STEP 3 · SECURE CONNECTION', 'පියවර 3 · ආරක්ෂිත Connection', 'படி 3 · பாதுகாப்பான Connection');
  String get doCodesMatchTitle => _pick('Do the codes match?', 'Codes දෙක සමානද?', 'Codes பொருந்துகின்றனவா?');
  String get doCodesMatchSubtitle => _pick(
        'Check that both phones display the same security code.',
        'Phones දෙකේම එකම Security Code එක පෙන්වනවාදැයි බලන්න.',
        'இரு Phones-களிலும் ஒரே Security Code தெரிகிறதா எனச் சரிபார்க்கவும்.',
      );
  String get codesMatch => _pick('Codes match', 'Codes සමානයි', 'Codes பொருந்துகின்றன');
  String get rejectConnection => _pick('Reject connection', 'Connection ප්‍රතික්ෂේප කරන්න', 'Connection-ஐ நிராகரி');
  String get waitingForPeerCode => _pick(
        'Waiting for the other phone to confirm the matching code...',
        'අනෙක් Phone එක Code එක තහවුරු කරනකල් බලා සිටී...',
        'மற்ற Phone Code-ஐ உறுதிப்படுத்தும் வரை காத்திருக்கிறது...',
      );
  String get acceptContentTitle => _pick('Accept incoming content?', 'එන Cards ලබාගන්නද?', 'வரும் Cards-ஐ ஏற்கவா?');
  String get acceptAndReceive => _pick('Accept & receive', 'පිළිගෙන ලබාගන්න', 'ஏற்றுப் பெறவும்');
  String get decline => _pick('Decline', 'එපා', 'நிராகரி');
  String get waitingForReceiverConsent => _pick(
        'Waiting for the receiving phone to accept...',
        'ලබාගන්නා Phone එක පිළිගන්නකල් බලා සිටී...',
        'பெறும் Phone ஏற்கும் வரை காத்திருக்கிறது...',
      );

  // Transfer & completion
  String get transferTitle => _pick('Sharing content', 'Share වෙමින් පවතී', 'Share ஆகிறது...');
  String get receivingTitle => _pick('Receiving content', 'ලැබෙමින් පවතී', 'பெறப்படுகிறது...');
  String get cancelTransfer => _pick('Cancel transfer', 'Share කිරීම නවත්වන්න', 'Share-ஐ ரத்து செய்');
  String get sentSuccessfullyTitle => _pick('Sent successfully', 'සාර්ථකව යැව්වා', 'வெற்றிகரமாக அனுப்பப்பட்டது');
  String get sentSuccessfullySubtitle => _pick(
        'The receiving device can now review and import the content.',
        'ලබාගන්නා Device එකට දැන් Cards බලා Import කරන්න පුළුවන්.',
        'பெறும் Device இப்போது உள்ளடக்கத்தைப் பார்த்து Import செய்யலாம்.',
      );
  String get sentNotImportedNote => _pick(
        'Sent does not mean imported. Existing cards on the receiving phone remain unchanged until the caregiver confirms import.',
        'යැවූ පමණින් Import නොවේ. Caregiver තහවුරු කරන තුරු අනෙක් Phone එකේ තියෙන Cards වෙනස් නොවේ.',
        'அனுப்பப்பட்டது என்பது Import செய்யப்பட்டது அல்ல. Caregiver உறுதிப்படுத்தும் வரை இருக்கும் Cards மாறாது.',
      );

  // Destination picker
  String get chooseDestinationTitle => _pick('Where should it go?', 'මෙය කොහේටද දාන්න ඕනේ?', 'இது எங்கே செல்ல வேண்டும்?');
  String get chooseDestinationSubtitle => _pick(
        'Choose Home or an existing folder.',
        'Home හෝ තියෙන Folder එකක් තෝරන්න.',
        'Home அல்லது இருக்கும் Folder ஒன்றைத் தேர்ந்தெடுக்கவும்.',
      );
  String get searchFoldersHint => _pick('Search folders', 'Folders සොයන්න', 'Folders தேடு');
  String get useSelectedDestination => _pick('Use selected destination', 'තෝරපු තැන භාවිතා කරන්න', 'தேர்ந்தெடுத்த இடத்தைப் பயன்படுத்து');
  String get cardsImportedTitle => _pick('Cards imported', 'Cards Import කරන ලදී', 'Cards Import செய்யப்பட்டது');
}
