/// Trilingual (EN/SI/TA) caregiver-friendly strings for native external file import.
class ExternalImportStrings {
  final String language;

  const ExternalImportStrings(this.language);

  String _pick(String en, String si, String ta) {
    if (language == 'si') return si;
    if (language == 'ta') return ta;
    return en;
  }

  String get appBarReading => _pick(
        'Import to Simple AAC',
        'Simple AAC වෙත ආයාත කරන්න',
        'Simple AAC இல் இறக்குமதி செய்க',
      );
  String get appBarLock => _pick(
        'Caregiver approval',
        'රැකබලාගන්නාගේ අනුමැතිය',
        'பராமரிப்பாளர் அனுமதி',
      );
  String get appBarCards => _pick(
        'Import shared cards',
        'බෙදාගත් කාඩ්පත් ආයාත කරන්න',
        'பகிர்ந்த அட்டைகளை இறக்குமதி செய்க',
      );
  String get appBarRestore => _pick(
        'Restore full backup',
        'සම්පූර්ණ උපස්ථය ප්‍රතිසාධනය කරන්න',
        'முழு காப்பை மீட்டெடுக்கவும்',
      );
  String get appBarProgress => _pick(
        'Importing...',
        'ආයාත වෙමින් පවතී...',
        'இறக்குமதி செய்யப்படுகிறது...',
      );
  String get appBarSuccess => _pick(
        'Import complete',
        'ආයාත කිරීම සම්පූර්ණයි',
        'இறக்குமதி முடிந்தது',
      );
  String get appBarError => _pick(
        'Could not import',
        'ආයාත කළ නොහැකි විය',
        'இறக்குமதி செய்ய முடியவில்லை',
      );

  String get preparingHeading => _pick(
        'Preparing your file...',
        'ඔබගේ ගොනුව සූදානම් කරමින්...',
        'உங்கள் கோப்பு தயாராகிறது...',
      );
  String get checkingHeading => _pick(
        'Checking your Simple AAC file...',
        'ඔබගේ Simple AAC ගොනුව පරීක්ෂා කරමින්...',
        'உங்கள் Simple AAC கோப்பு சரிபார்க்கப்படுகிறது...',
      );
  String get readingSubtitle => _pick(
        'Reading and checking the file. Keep Simple AAC open.',
        'ගොනුව කියවා පරීක්ෂා කරමින් පවතී. Simple AAC විවෘතව තබන්න.',
        'கோப்பு படிக்கப்பட்டு சரிபார்க்கப்படுகிறது. Simple AAC ஐ திறந்தே வைத்திருக்கவும்.',
      );
  String get fileReceivedStep => _pick(
        'File received',
        'ගොනුව ලැබුණි',
        'கோப்பு பெறப்பட்டது',
      );
  String get checkingContentsStep => _pick(
        'Checking package contents',
        'පැකේජයේ අන්තර්ගතය පරීක්ෂා කරමින්',
        'தொகுப்பின் உள்ளடக்கம் சரிபார்க்கப்படுகிறது',
      );

  String get caregiverHeading => _pick(
        'Caregiver approval needed',
        'රැකබලාගන්නාගේ අනුමැතිය අවශ්‍යයි',
        'பராமரிப்பாளர் அனுமதி தேவை',
      );
  String get caregiverBody => _pick(
        'Only a caregiver can import or restore files.',
        'ගොනු ආයාත කිරීමට හෝ ප්‍රතිසාධනය කිරීමට හැක්කේ රැකබලාගන්නෙකුට පමණි.',
        'பராமரிப்பாளர் மட்டுமே கோப்புகளை இறக்குமதி அல்லது மீட்டெடுக்க முடியும்.',
      );
  String get unlockPreview => _pick(
        'Unlock preview',
        'පෙරදසුන අගුළු හරින්න',
        'முன்னோட்டத்தைத் திறக்கவும்',
      );

  String get cardsReadyHeading => _pick(
        'Ready to import',
        'ආයාත කිරීමට සූදානම්',
        'இறக்குமதிக்குத் தயார்',
      );
  String get validCardPackageBadge => _pick(
        'Valid card package',
        'වලංගු කාඩ්පත් පැකේජයකි',
        'செல்லுபடியாகும் அட்டைத் தொகுப்பு',
      );
  String get packageContentsTitle => _pick(
        'Package contents',
        'පැකේජයේ අන්තර්ගතය',
        'தொகுப்பு உள்ளடக்கம்',
      );
  String get existingCardsSafeTitle => _pick(
        'Your existing cards stay safe.',
        'ඔබගේ දැනට පවතින කාඩ්පත් සුරක්ෂිතයි.',
        'உங்கள் தற்போதைய அட்டைகள் பாதுகாப்பாக இருக்கும்.',
      );
  String get existingCardsSafeBody => _pick(
        'Choose a category and review any duplicate cards before importing.',
        'ආයාත කිරීමට පෙර ප්‍රවර්ගයක් තෝරා අනුපිටපත් කාඩ්පත් පරීක්ෂා කරන්න.',
        'இறக்குமதி செய்யும் முன் வகையைத் தேர்ந்தெடுத்து நகல் அட்டைகளைச் சரிபார்க்கவும்.',
      );
  String get importCardsButton => _pick(
        'Import cards',
        'කාඩ්පත් ආයාත කරන්න',
        'அட்டைகளை இறக்குமதி செய்',
      );

  String get backupReadyHeading => _pick(
        'Backup ready to restore',
        'ප්‍රතිසාධනයට උපස්ථය සූදානම්',
        'மீட்டெடுக்க காப்பு தயார்',
      );
  String get validFullBackupBadge => _pick(
        'Valid full backup',
        'වලංගු සම්පූර්ණ උපස්ථයකි',
        'செல்லுபடியாகும் முழு காப்பு',
      );
  String get createdLabel => _pick('Created', 'සාදන ලද්දේ', 'உருவாக்கப்பட்டது');
  String get sizeLabel => _pick('File size', 'ගොනු ප්‍රමාණය', 'கோப்பு அளவு');
  String get cardsLabel => _pick('Cards', 'කාඩ්පත්', 'அட்டைகள்');
  String get categoriesLabel => _pick('Categories', 'ප්‍රවර්ග', 'வகைகள்');
  String get imagesLabel => _pick('Images / GIFs', 'රූප / GIF', 'படங்கள் / GIF');
  String get recordingsLabel => _pick('Recordings', 'හඬ පටිගත කිරීම්', 'குரல் பதிவுகள்');

  String get restoreWarningTitle => _pick(
        'Restoring replaces existing board data.',
        'ප්‍රතිසාධනය කිරීමෙන් දැනට ඇති පුවරු දත්ත ප්‍රතිස්ථාපනය වේ.',
        'மீட்டெடுப்பது தற்போதைய பலகை தரவை மாற்றும்.',
      );
  String get restoreWarningBody => _pick(
        'A safety backup will be created and verified first. Your caregiver lock and PIN stay active.',
        'පළමුව ආරක්ෂිත උපස්ථයක් සාදා සත්‍යාපනය කෙරේ. ඔබගේ රැකබලාගන්නාගේ අගුළ සහ PIN සක්‍රීයව පවතී.',
        'முதலில் பாதுகாப்பு காப்பு உருவாக்கப்பட்டு சரிபார்க்கப்படும். உங்கள் பராமரிப்பாளர் பூட்டும் PIN-உம் செயலில் இருக்கும்.',
      );
  String get restoreConfirmCheckbox => _pick(
        'I understand that my current board data will be replaced.',
        'මගේ දැනට පවතින පුවරු දත්ත ප්‍රතිස්ථාපනය වන බව මම තේරුම් ගනිමි.',
        'எனது தற்போதைய பலகை தரவு மாற்றப்படும் என்பதை நான் புரிந்துகொள்கிறேன்.',
      );
  String get restoreBackupButton => _pick(
        'Restore backup',
        'උපස්ථය ප්‍රතිසාධනය කරන්න',
        'காப்பை மீட்டெடுக்கவும்',
      );

  String get progressImportingCards => _pick(
        'Importing cards...',
        'කාඩ්පත් ආයාත කරමින්...',
        'அட்டைகள் இறக்குமதி செய்யப்படுகின்றன...',
      );
  String get progressRestoringBackup => _pick(
        'Restoring backup...',
        'උපස්ථය ප්‍රතිසාධනය කරමින්...',
        'காப்பு மீட்டெடுக்கப்படுகிறது...',
      );
  String get keepAppOpen => _pick(
        'Please keep the app open.',
        'කරුණාකර යෙදුම විවෘතව තබන්න.',
        'தயவுசெய்து செயலியைத் திறந்தே வைத்திருக்கவும்.',
      );
  String get stageValidated => _pick(
        'Package validated',
        'පැකේජය සත්‍යාපනය විය',
        'தொகுப்பு சரிபார்க்கப்பட்டது',
      );
  String get stageSafetySnapshot => _pick(
        'Safety backup verified',
        'ආරක්ෂිත උපස්ථය සත්‍යාපනය විය',
        'பாதுகாப்பு காப்பு சரிபார்க்கப்பட்டது',
      );
  String get stageApplyingCards => _pick(
        'Adding cards & media',
        'කාඩ්පත් සහ මාධ්‍ය එක් කරමින්',
        'அட்டைகள் மற்றும் ஊடகங்கள் சேர்க்கப்படுகின்றன',
      );
  String get stageApplyingBackup => _pick(
        'Restoring board data',
        'පුවරු දත්ත ප්‍රතිසාධනය කරමින්',
        'பலகை தரவு மீட்டெடுக்கப்படுகிறது',
      );

  String get successCardsHeading => _pick(
        'Cards imported',
        'කාඩ්පත් ආයාත කරන ලදී',
        'அட்டைகள் இறக்குமதி செய்யப்பட்டன',
      );
  String get successBackupHeading => _pick(
        'Backup restored',
        'උපස්ථය ප්‍රතිසාධනය කරන ලදී',
        'காப்பு மீட்டெடுக்கப்பட்டது',
      );
  String get successSafetyPreserved => _pick(
        'Your pre-restore safety backup has been preserved.',
        'ප්‍රතිසාධනයට පෙර ගත් ආරක්ෂිත උපස්ථය සුරැකිව ඇත.',
        'மீட்டெடுப்பிற்கு முந்தைய பாதுகாப்பு காப்பு சேமிக்கப்பட்டுள்ளது.',
      );

  String get cancel => _pick('Cancel', 'අවලංගු කරන්න', 'ரத்து செய்');
  String get close => _pick('Close', 'වසන්න', 'மூடு');
  String get done => _pick('Done', 'අවසන්', 'முடிந்தது');
  String get retry => _pick('Retry', 'නැවත උත්සාහ කරන්න', 'மீண்டும் முயற்சி');

  ({String heading, String body}) errorCopy(String code) {
    switch (code) {
      case 'NOT_SIMPLE_AAC_FILE':
        return (
          heading: _pick(
            'This file is not supported',
            'මෙම ගොනුව සහාය නොදක්වයි',
            'இந்தக் கோப்பு ஆதரிக்கப்படவில்லை',
          ),
          body: _pick(
            'Choose a valid Simple AAC card package or full backup. No existing data was changed.',
            'වලංගු Simple AAC කාඩ්පත් පැකේජයක් හෝ සම්පූර්ණ උපස්ථයක් තෝරන්න. පවතින දත්ත වෙනස් නොවීය.',
            'செல்லுபடியாகும் Simple AAC அட்டைத் தொகுப்பு அல்லது முழு காப்பைத் தேர்ந்தெடுக்கவும். எந்தத் தரவும் மாற்றப்படவில்லை.',
          ),
        );
      case 'CORRUPTED_ARCHIVE':
        return (
          heading: _pick(
            'This file is damaged',
            'මෙම ගොනුව හානි වී ඇත',
            'இந்தக் கோப்பு சேதமடைந்துள்ளது',
          ),
          body: _pick(
            'Ask the sender for a new copy or export it again. No existing data was changed.',
            'යවන්නාගෙන් නව පිටපතක් ඉල්ලන්න හෝ නැවත නිර්යාත කරන්න. පවතින දත්ත වෙනස් නොවීය.',
            'அனுப்புநரிடம் புதிய நகலைக் கேட்கவும் அல்லது மீண்டும் ஏற்றுமதி செய்யவும். எந்தத் தரவும் மாற்றப்படவில்லை.',
          ),
        );
      case 'INCOMPLETE_OR_READ_FAILED':
        return (
          heading: _pick(
            'File download is incomplete',
            'ගොනුව බාගත කිරීම සම්පූර්ණ නැත',
            'கோப்பு பதிவிறக்கம் முழுமையடையவில்லை',
          ),
          body: _pick(
            'Download the entire file and open or share it again.',
            'සම්පූර්ණ ගොනුව බාගත කර නැවත විවෘත කරන්න හෝ බෙදාගන්න.',
            'முழு கோப்பையும் பதிவிறக்கம் செய்து மீண்டும் திறக்கவும் அல்லது பகிரவும்.',
          ),
        );
      case 'OFFLINE_REMOTE_FILE':
        return (
          heading: _pick(
            'File unavailable offline',
            'නොබැඳිව ගොනුව ලබාගත නොහැක',
            'ஆஃப்லைனில் கோப்பு கிடைக்கவில்லை',
          ),
          body: _pick(
            'Download it first while connected to the internet, then share or open it again.',
            'අන්තර්ජාලයට සම්බන්ධ වූ විට පළමුව එය බාගත කර නැවත බෙදාගන්න.',
            'இணையத்தில் இணைந்திருக்கும்போது முதலில் பதிவிறக்கி மீண்டும் பகிரவும்.',
          ),
        );
      case 'PERMISSION_DENIED':
      case 'FILE_UNAVAILABLE':
      case 'UNSUPPORTED_URI_SCHEME':
      case 'READ_FAILED':
        return (
          heading: _pick(
            'File unavailable',
            'ගොනුව ලබාගත නොහැක',
            'கோப்பு கிடைக்கவில்லை',
          ),
          body: _pick(
            'The source app could not provide access. Open or share the file again from its source app.',
            'මූලාශ්‍ර යෙදුමෙන් ප්‍රවේශය ලබා දීමට නොහැකි විය. මූලාශ්‍ර යෙදුමෙන් නැවත විවෘත කරන්න.',
            'மூல செயலியால் அணுகலை வழங்க முடியவில்லை. மூல செயலியிலிருந்து மீண்டும் திறக்கவும்.',
          ),
        );
      case 'FILE_TOO_LARGE':
      case 'UNSAFE_EXPANSION':
        return (
          heading: _pick(
            'This file is too large to import safely',
            'මෙම ගොනුව ආරක්ෂිතව ආයාත කිරීමට ඉතා විශාලයි',
            'இந்தக் கோப்பு பாதுகாப்பாக இறக்குமதி செய்ய முடியாத அளவு பெரியது',
          ),
          body: _pick(
            'Try a smaller export or use a device with more available memory.',
            'කුඩා නිර්යාතයක් උත්සාහ කරන්න හෝ වැඩි මතකයක් ඇති උපාංගයක් භාවිතා කරන්න.',
            'சிறிய ஏற்றுமதியை முயற்சிக்கவும் அல்லது அதிக நினைவகம் கொண்ட சாதனத்தைப் பயன்படுத்தவும்.',
          ),
        );
      case 'INSUFFICIENT_STORAGE':
        return (
          heading: _pick(
            'Not enough storage',
            'ප්‍රමාණවත් ගබඩා ඉඩක් නොමැත',
            'போதுமான சேமிப்பிடம் இல்லை',
          ),
          body: _pick(
            'Free some device storage and try again.',
            'උපාංගයේ ඉඩ කිහිපයක් නිදහස් කර නැවත උත්සාහ කරන්න.',
            'சாதன சேமிப்பிடத்தில் சிறிது இடத்தை காலி செய்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
      case 'UNSUPPORTED_VERSION':
        return (
          heading: _pick(
            'This backup needs a different app version',
            'මෙම උපස්ථයට වෙනස් යෙදුම් අනුවාදයක් අවශ්‍යයි',
            'இந்தக் காப்பிற்கு வேறு செயலி பதிப்பு தேவை',
          ),
          body: _pick(
            'Update Simple AAC or obtain a compatible export.',
            'Simple AAC යාවත්කාලීන කරන්න හෝ ගැළපෙන නිර්යාතයක් ලබාගන්න.',
            'Simple AAC ஐ புதுப்பிக்கவும் அல்லது பொருந்தக்கூடிய ஏற்றுமதியைப் பெறவும்.',
          ),
        );
      case 'UNSAFE_ARCHIVE':
        return (
          heading: _pick(
            'This file cannot be imported safely',
            'මෙම ගොනුව ආරක්ෂිතව ආයාත කළ නොහැක',
            'இந்தக் கோப்பைப் பாதுகாப்பாக இறக்குமதி செய்ய முடியாது',
          ),
          body: _pick(
            'Export a fresh package from Simple AAC. No existing data was changed.',
            'Simple AAC වෙතින් නව පැකේජයක් නිර්යාත කරන්න. පවතින දත්ත වෙනස් නොවීය.',
            'Simple AAC இலிருந்து புதிய தொகுப்பை ஏற்றுமதி செய்யவும். எந்தத் தரவும் மாற்றப்படவில்லை.',
          ),
        );
      case 'CAREGIVER_CANCELLED':
        return (
          heading: _pick(
            'Import cancelled',
            'ආයාත කිරීම අවලංගු කරන ලදී',
            'இறக்குமதி ரத்து செய்யப்பட்டது',
          ),
          body: _pick(
            'No import was applied.',
            'කිසිදු ආයාත කිරීමක් සිදු නොවීය.',
            'எந்த இறக்குமதியும் செய்யப்படவில்லை.',
          ),
        );
      case 'CONCURRENT_OPERATION':
        return (
          heading: _pick(
            'Another import is in progress',
            'තවත් ආයාත කිරීමක් ක්‍රියාත්මක වෙමින් පවතී',
            'மற்றொரு இறக்குமதி நடந்து கொண்டிருக்கிறது',
          ),
          body: _pick(
            'Finish or safely cancel the current operation first.',
            'පළමුව දැනට ක්‍රියාත්මක කාර්යය අවසන් කරන්න හෝ අවලංගු කරන්න.',
            'முதலில் தற்போதைய செயல்முறையை முடிக்கவும் அல்லது ரத்து செய்யவும்.',
          ),
        );
      case 'MULTIPLE_FILES_NOT_SUPPORTED':
        return (
          heading: _pick(
            'Select one file at a time',
            'වරකට එක් ගොනුවක් පමණක් තෝරන්න',
            'ஒரு நேரத்தில் ஒரு கோப்பை மட்டும் தேர்ந்தெடுக்கவும்',
          ),
          body: _pick(
            'Share one Simple AAC file and try again.',
            'එක් Simple AAC ගොනුවක් බෙදාගෙන නැවත උත්සාහ කරන්න.',
            'ஒரு Simple AAC கோப்பை மட்டும் பகிர்ந்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
      case 'SAFETY_SNAPSHOT_FAILED':
        return (
          heading: _pick(
            'Could not create a safety backup',
            'ආරක්ෂිත උපස්ථයක් සෑදීමට නොහැකි විය',
            'பாதுகாப்பு காப்பை உருவாக்க முடியவில்லை',
          ),
          body: _pick(
            'Restore was not started. Free storage or try again.',
            'ප්‍රතිසාධනය ආරම්භ නොකරන ලදී. ඉඩ නිදහස් කර නැවත උත්සාහ කරන්න.',
            'மீட்டெடுப்பு தொடங்கப்படவில்லை. சேமிப்பிடத்தை காலி செய்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
      case 'RESTORE_FAILED_PRESERVED':
        return (
          heading: _pick(
            'Restore could not be completed',
            'ප්‍රතිසාධනය සම්පූර්ණ කිරීමට නොහැකි විය',
            'மீட்டெடுப்பை முடிக்க முடியவில்லை',
          ),
          body: _pick(
            'Your original board data was preserved.',
            'ඔබගේ මුල් පුවරු දත්ත සුරැකිව තබා ඇත.',
            'உங்கள் அசல் பலகை தரவு பாதுகாக்கப்பட்டுள்ளது.',
          ),
        );
      default:
        return (
          heading: _pick(
            'Could not import file',
            'ගොනුව ආයාත කිරීමට නොහැකි විය',
            'கோப்பை இறக்குமதி செய்ய முடியவில்லை',
          ),
          body: _pick(
            'Choose a valid Simple AAC card package or full backup and try again.',
            'වලංගු Simple AAC කාඩ්පත් පැකේජයක් හෝ සම්පූර්ණ උපස්ථයක් තෝරා නැවත උත්සාහ කරන්න.',
            'செல்லுபடியாகும் Simple AAC அட்டைத் தொகுப்பு அல்லது முழு காப்பைத் தேர்ந்தெடுத்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
    }
  }
}
