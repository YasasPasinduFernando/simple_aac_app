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

  String get shareNearbyTitle => _pick('Share Nearby', 'ආසන්නව බෙදාගන්න', 'அருகில் பகிரவும்');
  String get receiveNearbyTitle => _pick('Receive Nearby', 'ආසන්නව ලබාගන්න', 'அருகில் பெறவும்');
  String get shareViaOtherApps => _pick('Share via Other Apps', 'වෙනත් යෙදුම් හරහා බෙදාගන්න', 'பிற செயலிகள் வழியாகப் பகிரவும்');
  String get saveAsFile => _pick('Save as File', 'ගොනුවක් ලෙස සුරකින්න', 'கோப்பாகச் சேமிக்கவும்');
  String get cancel => _pick('Cancel', 'අවලංගු කරන්න', 'ரத்து செய்');
  String get done => _pick('Done', 'අවසන්', 'முடிந்தது');
  String get back => _pick('Back', 'ආපසු', 'பின்செல்');
  String get continueLabel => _pick('Continue', 'ඉදිරියට යන්න', 'தொடரவும்');
  String get retry => _pick('Retry', 'නැවත උත්සාහ කරන්න', 'மீண்டும் முயற்சிக்கவும்');
  String get scanAgain => _pick('Scan again', 'නැවත සොයන්න', 'மீண்டும் தேடு');
  String get checkSettings => _pick('Check my settings', 'සැකසුම් පරීක්ෂා කරන්න', 'அமைப்புகளைச் சரிபார்');
  String get useFileSharingInstead => _pick('Use file sharing instead', 'ඒ වෙනුවට ගොනු බෙදාගැනීම භාවිතා කරන්න', 'பதிலாக கோப்பு பகிர்வைப் பயன்படுத்து');
  String get stopReceiving => _pick('Stop receiving', 'ලබාගැනීම නවත්වන්න', 'பெறுவதை நிறுத்து');

  // Setup & readiness
  String get setupStepEyebrow => _pick('STEP 1 · GET READY', 'පියවර 1 · සූදානම් වන්න', 'படி 1 · தயாராகுங்கள்');
  String get setupTitle => _pick('Check your connection', 'ඔබේ සම්බන්ධතාවය පරීක්ෂා කරන්න', 'உங்கள் இணைப்பைச் சரிபார்க்கவும்');
  String get setupSubtitle => _pick(
        'Enable only what this Android version requires.',
        'මෙම Android අනුවාදයට අවශ්‍ය දේ පමණක් සබල කරන්න.',
        'இந்த Android பதிப்பிற்குத் தேவையானவற்றை மட்டும் இயக்கவும்.',
      );
  String get setupFooterNote => _pick(
        'Internet and a shared router are not required. Location is shown only when the platform requires it.',
        'අන්තර්ජාලය හෝ රවුටරයක් අවශ්‍ය නොවේ. ස්ථාන සේවා පෙන්වන්නේ මෙහෙයුම් පද්ධතියට අවශ්‍ය නම් පමණි.',
        'இணையம் அல்லது ரூட்டர் தேவையில்லை. Android தேவைப்படும்போது மட்டுமே இருப்பிடம் கேட்கப்படும்.',
      );
  String get bluetoothLabel => _pick('Bluetooth', 'බ්ලූටූත්', 'புளூடூத்');
  String get wifiLabel => _pick('Wi-Fi', 'Wi-Fi', 'Wi-Fi');
  String get locationLabel => _pick('Location', 'ස්ථානය (Location)', 'இருப்பிடம் (Location)');
  String get permissionsLabel => _pick('Required permissions', 'අවශ්‍ය අවසර', 'தேவையான அனுமதிகள்');
  String get gmsLabel => _pick('Google Play Services', 'Google Play Services', 'Google Play Services');
  String get readyLabel => _pick('Ready', 'සූදානම්', 'தயார்');
  String get allowedLabel => _pick('Allowed', 'අවසර දී ඇත', 'அனுமதிக்கப்பட்டது');
  String get turnOnLabel => _pick('Turn on', 'සක්‍රිය කරන්න', 'இயக்கு');
  String get enableLabel => _pick('Enable', 'සබල කරන්න', 'இயக்கு');
  String get allowLabel => _pick('Allow', 'අවසර දෙන්න', 'அனுமதி');
  String get openSettingsLabel => _pick('Open Settings', 'සැකසුම් විවෘත කරන්න', 'அமைப்புகளைத் திற');
  String get requiredOnThisPhone => _pick('Required on this phone', 'මෙම දුරකථනයේ අවශ්‍යයි', 'இந்தத் தொலைபேசியில் தேவை');
  String get actionNeeded => _pick('Action needed', 'ක්‍රියාමාර්ගයක් අවශ්‍යයි', 'நடவடிக்கை தேவை');
  String get unavailableLabel => _pick('Unavailable', 'නොමැත', 'கிடைக்கவில்லை');

  // Discovery & advertising
  String get findDevicesEyebrow => _pick('STEP 2 · CHOOSE DEVICE', 'පියවර 2 · උපාංගය තෝරන්න', 'படி 2 · சாதனத்தைத் தேர்ந்தெடு');
  String get devicesNearbyTitle => _pick('Devices nearby', 'අසල ඇති උපාංග', 'அருகிலுள்ள சாதனங்கள்');
  String get devicesNearbySubtitle => _pick(
        'Ask the other person to open Receive Nearby.',
        'අනෙක් පුද්ගලයාට Receive Nearby විවෘත කරන ලෙස කියන්න.',
        'மற்றவரின் தொலைபேசியில் Receive Nearby திறக்கச் சொல்லுங்கள்.',
      );
  String get availableReceivers => _pick('Available receivers', 'ලබා ගත හැකි උපාංග', 'கிடைக்கும் சாதனங்கள்');
  String get readyToReceiveSubtitle => _pick('Ready to receive', 'ලබාගැනීමට සූදානම්', 'பெறத் தயாராக உள்ளது');
  String get readyToReceiveTitle => _pick('Ready to receive', 'ලබාගැනීමට සූදානම්', 'பெறத் தயாராக உள்ளது');
  String get readyToReceiveHint => _pick(
        'Keep this screen open while the other phone connects.',
        'අනෙක් දුරකථනය සම්බන්ධ වන තුරු මෙම තිරය විවෘතව තබන්න.',
        'மற்ற தொலைபேசி இணையும் வரை இந்தத் திரையைத் திறந்தே வைத்திருக்கவும்.',
      );
  String get yourVisibleName => _pick('Your visible name', 'පෙනෙන උපාංග නම', 'உங்கள் தெரியும் பெயர்');
  String get waitingForSender => _pick('Waiting for sender', 'යවන්නා බලාපොරොත්තුවෙන්', 'அனுப்புநருக்காகக் காத்திருக்கிறது');
  String get noDevicesFoundTitle => _pick('No devices found', 'උපාංග හමු නොවීය', 'சாதனங்கள் எதுவும் கிடைக்கவில்லை');
  String get noDevicesFoundSubtitle => _pick(
        'We did not find a receiver during this scan.',
        'මෙම සෙවීමේදී ලබාගන්නා උපාංගයක් හමු නොවීය.',
        'இந்தத் தேடலில் பெறும் சாதனம் எதுவும் கிடைக்கவில்லை.',
      );

  // Verification & offer
  String get verifyEyebrow => _pick('STEP 3 · SECURE CONNECTION', 'පියවර 3 · ආරක්ෂිත සම්බන්ධතාවය', 'படி 3 · பாதுகாப்பான இணைப்பு');
  String get doCodesMatchTitle => _pick('Do the codes match?', 'කේත ගැලපේද?', 'குறியீடுகள் பொருந்துகின்றனவா?');
  String get doCodesMatchSubtitle => _pick(
        'Check that both phones display the same security code.',
        'දුරකථන දෙකේම එකම ආරක්ෂක කේතය පෙන්වන්නේදැයි පරීක්ෂා කරන්න.',
        'இரு தொலைபேசிகளிலும் ஒரே பாதுகாப்புக் குறியீடு தெரிகிறதா எனச் சரிபார்க்கவும்.',
      );
  String get codesMatch => _pick('Codes match', 'කේත ගැලපේ', 'குறியீடுகள் பொருந்துகின்றன');
  String get rejectConnection => _pick('Reject connection', 'සම්බන්ධතාව ප්‍රතික්ෂේප කරන්න', 'இணைப்பை நிராகரி');
  String get waitingForPeerCode => _pick(
        'Waiting for the other phone to confirm the matching code...',
        'අනෙක් දුරකථනය කේතය තහවුරු කරන තුරු රැඳී සිටිමින්...',
        'மற்ற தொலைபேசி குறியீட்டை உறுதிப்படுத்தும் வரை காத்திருக்கிறது...',
      );
  String get acceptContentTitle => _pick('Accept incoming content?', 'ලැබෙන අන්තර්ගතය පිළිගන්නද?', 'வரும் உள்ளடக்கத்தை ஏற்கவா?');
  String get acceptAndReceive => _pick('Accept & receive', 'පිළිගෙන ලබාගන්න', 'ஏற்றுப் பெறவும்');
  String get decline => _pick('Decline', 'ප්‍රතික්ෂේප කරන්න', 'நிராகரி');
  String get waitingForReceiverConsent => _pick(
        'Waiting for the receiving phone to accept...',
        'ලබාගන්නා දුරකථනය පිළිගන්නා තුරු රැඳී සිටිමින්...',
        'பெறும் தொலைபேசி ஏற்கும் வரை காத்திருக்கிறது...',
      );

  // Transfer & completion
  String get transferTitle => _pick('Sharing content', 'අන්තර්ගතය බෙදාගනිමින්', 'உள்ளடக்கம் பகிரப்படுகிறது');
  String get receivingTitle => _pick('Receiving content', 'අන්තර්ගතය ලබාගනිමින්', 'உள்ளடக்கம் பெறப்படுகிறது');
  String get cancelTransfer => _pick('Cancel transfer', 'හුවමාරුව අවලංගු කරන්න', 'பரிமாற்றத்தை ரத்து செய்');
  String get sentSuccessfullyTitle => _pick('Sent successfully', 'සාර්ථකව යවන ලදී', 'வெற்றிகரமாக அனுப்பப்பட்டது');
  String get sentSuccessfullySubtitle => _pick(
        'The receiving device can now review and import the content.',
        'ලබාගන්නා උපාංගයට දැන් අන්තර්ගතය පරීක්ෂා කර ආයාත කළ හැක.',
        'பெறும் சாதனம் இப்போது உள்ளடக்கத்தை மதிப்பாய்வு செய்து இறக்குமதி செய்யலாம்.',
      );
  String get sentNotImportedNote => _pick(
        'Sent does not mean imported. Existing cards on the receiving phone remain unchanged until the caregiver confirms import.',
        'යැවීම යනු ආයාත කිරීම නොවේ. රැකබලාගන්නා තහවුරු කරන තුරු අනෙක් දුරකථනයේ පවතින කාඩ්පත් වෙනස් නොවේ.',
        'அனுப்பப்பட்டது என்பது இறக்குமதி செய்யப்பட்டது அல்ல. பராமரிப்பாளர் உறுதிப்படுத்தும் வரை இருக்கும் அட்டைகள் மாறாது.',
      );

  // Destination picker
  String get chooseDestinationTitle => _pick('Where should it go?', 'මෙය කොතැනට යා යුතුද?', 'இது எங்கே செல்ல வேண்டும்?');
  String get chooseDestinationSubtitle => _pick(
        'Choose Home or an existing folder.',
        'මුල් පිටුව හෝ පවතින ෆෝල්ඩරයක් තෝරන්න.',
        'முகப்பு அல்லது இருக்கும் கோப்புறையைத் தேர்ந்தெடுக்கவும்.',
      );
  String get searchFoldersHint => _pick('Search folders', 'ෆෝල්ඩර සොයන්න', 'கோப்புறைகளைத் தேடு');
  String get useSelectedDestination => _pick('Use selected destination', 'තෝරාගත් ස්ථානය භාවිතා කරන්න', 'தேர்ந்தெடுத்த இடத்தைப் பயன்படுத்து');
  String get cardsImportedTitle => _pick('Cards imported', 'කාඩ්පත් ආයාත කරන ලදී', 'அட்டைகள் இறக்குமதி செய்யப்பட்டன');
}
