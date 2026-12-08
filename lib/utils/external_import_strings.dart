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
        'Simple AAC වෙත Import කරන්න',
        'Simple AAC-க்கு Import செய்யவும்',
      );
  String get appBarLock => _pick(
        'Caregiver approval',
        'Caregiver අනුමැතිය',
        'Caregiver அனுமதி',
      );
  String get appBarCards => _pick(
        'Import shared cards',
        'Share කළ Cards Import කරන්න',
        'Share செய்த Cards-ஐ Import செய்யவும்',
      );
  String get appBarRestore => _pick(
        'Restore full backup',
        'සම්පූර්ණ Backup එක Restore කරන්න',
        'முழு Backup-ஐ Restore செய்யவும்',
      );
  String get appBarProgress => _pick(
        'Importing...',
        'Import වෙමින් පවතී...',
        'Import ஆகிறது...',
      );
  String get appBarSuccess => _pick(
        'Import complete',
        'Import එක සාර්ථකයි',
        'Import முடிந்தது',
      );
  String get appBarError => _pick(
        'Could not import',
        'Import කරන්න බැරි වුණා',
        'Import செய்ய முடியவில்லை',
      );

  String get preparingHeading => _pick(
        'Preparing your file...',
        'ඔයාගේ File එක සූදානම් කරමින්...',
        'உங்கள் File தயாராகிறது...',
      );
  String get checkingHeading => _pick(
        'Checking your Simple AAC file...',
        'Simple AAC File එක පරීක්ෂා කරමින්...',
        'Simple AAC File சரிபார்க்கப்படுகிறது...',
      );
  String get readingSubtitle => _pick(
        'Reading and checking the file. Keep Simple AAC open.',
        'File එක පරීක්ෂා කරමින් පවතී. Simple AAC විවෘතව තබන්න.',
        'File சரிபார்க்கப்படுகிறது. Simple AAC-ஐத் திறந்தே வைத்திருக்கவும்.',
      );
  String get fileReceivedStep => _pick(
        'File received',
        'File එක ලැබුණා',
        'File பெறப்பட்டது',
      );
  String get checkingContentsStep => _pick(
        'Checking package contents',
        'Package එකේ ඇති දේ පරීක්ෂා කරමින්',
        'Package உள்ளடக்கம் சரிபார்க்கப்படுகிறது',
      );

  String get caregiverHeading => _pick(
        'Caregiver approval needed',
        'Caregiver අනුමැතිය අවශ්‍යයි',
        'Caregiver அனுமதி தேவை',
      );
  String get caregiverBody => _pick(
        'Only a caregiver can import or restore files.',
        'Files Import හෝ Restore කරන්න පුළුවන් Caregiver කෙනෙකුට පමණයි.',
        'Caregiver மட்டுமே Files-ஐ Import அல்லது Restore செய்ய முடியும்.',
      );
  String get unlockPreview => _pick(
        'Unlock preview',
        'Preview එක Unlock කරන්න',
        'Preview-ஐ Unlock செய்யவும்',
      );

  String get cardsReadyHeading => _pick(
        'Ready to import',
        'Import කිරීමට සූදානම්',
        'Import செய்யத் தயார்',
      );
  String get validCardPackageBadge => _pick(
        'Valid card package',
        'නිවැරදි Card Package එකකි',
        'சரியான Card Package',
      );
  String get packageContentsTitle => _pick(
        'Package contents',
        'Package එකේ ඇති දේ',
        'Package உள்ளடக்கம்',
      );
  String get existingCardsSafeTitle => _pick(
        'Your existing cards stay safe.',
        'ඔයාගේ දැනට තියෙන Cards සුරක්ෂිතයි.',
        'உங்கள் தற்போதைய Cards பாதுகாப்பாக இருக்கும்.',
      );
  String get existingCardsSafeBody => _pick(
        'Choose a category and review any duplicate cards before importing.',
        'Import කරන්න කලින් Category එකක් තෝරා Duplicate Cards බලන්න.',
        'Import செய்யும் முன் Category-ஐத் தேர்ந்தெடுத்து Duplicate Cards-ஐச் சரிபார்க்கவும்.',
      );
  String get importCardsButton => _pick(
        'Import cards',
        'Cards Import කරන්න',
        'Cards-ஐ Import செய்',
      );

  String get backupReadyHeading => _pick(
        'Backup ready to restore',
        'Backup එක Restore කිරීමට සූදානම්',
        'Backup Restore செய்யத் தயார்',
      );
  String get validFullBackupBadge => _pick(
        'Valid full backup',
        'නිවැරදි සම්පූර්ණ Backup එකකි',
        'சரியான முழு Backup',
      );
  String get createdLabel => _pick('Created', 'සෑදූ දිනය', 'உருவாக்கப்பட்டது');
  String get sizeLabel => _pick('File size', 'File ප්‍රමාණය', 'File அளவு');
  String get cardsLabel => _pick('Cards', 'Cards', 'Cards');
  String get categoriesLabel => _pick('Categories', 'Categories', 'Categories');
  String get imagesLabel => _pick('Images / GIFs', 'Images / GIFs', 'Images / GIFs');
  String get recordingsLabel => _pick('Recordings', 'Voice Recordings', 'Voice Recordings');

  String get restoreWarningTitle => _pick(
        'Restoring replaces existing board data.',
        'Restore කළ විට දැනට තියෙන Board දත්ත වෙනුවට මෙය ආදේශ වේ.',
        'Restore செய்யும்போது தற்போதைய Board தரவு மாற்றப்படும்.',
      );
  String get restoreWarningBody => _pick(
        'A safety backup will be created and verified first. Your caregiver lock and PIN stay active.',
        'පළමුව ආරක්ෂිත Backup එකක් සාදා පරීක්ෂා කෙරේ. ඔයාගේ Caregiver Lock සහ PIN එලෙසම පවතී.',
        'முதலில் பாதுகாப்பு Backup உருவாக்கப்பட்டு சரிபார்க்கப்படும். உங்கள் Caregiver Lock மற்றும் PIN அப்படியே இருக்கும்.',
      );
  String get restoreConfirmCheckbox => _pick(
        'I understand that my current board data will be replaced.',
        'මගේ දැනට තියෙන Board දත්ත වෙනස් වන බව මම තේරුම් ගනිමි.',
        'எனது தற்போதைய Board தரவு மாற்றப்படும் என்பதை நான் புரிந்துகொள்கிறேன்.',
      );
  String get restoreBackupButton => _pick(
        'Restore backup',
        'Backup එක Restore කරන්න',
        'Backup-ஐ Restore செய்யவும்',
      );

  String get progressImportingCards => _pick(
        'Importing cards...',
        'Cards Import වෙමින් පවතී...',
        'Cards Import ஆகின்றன...',
      );
  String get progressRestoringBackup => _pick(
        'Restoring backup...',
        'Backup එක Restore වෙමින් පවතී...',
        'Backup Restore ஆகிறது...',
      );
  String get keepAppOpen => _pick(
        'Please keep the app open.',
        'කරුණාකර App එක විවෘතව තබන්න.',
        'தயவுசெய்து App-ஐத் திறந்தே வைத்திருக்கவும்.',
      );
  String get stageValidated => _pick(
        'Package validated',
        'Package එක පරීක්ෂා කළා',
        'Package சரிபார்க்கப்பட்டது',
      );
  String get stageSafetySnapshot => _pick(
        'Safety backup verified',
        'ආරක්ෂිත Backup එක තහවුරු කළා',
        'பாதுகாப்பு Backup சரிபார்க்கப்பட்டது',
      );
  String get stageApplyingCards => _pick(
        'Adding cards & media',
        'Cards සහ Media එකතු කරමින්',
        'Cards மற்றும் Media சேர்க்கப்படுகின்றன',
      );
  String get stageApplyingBackup => _pick(
        'Restoring board data',
        'Board දත්ත Restore කරමින්',
        'Board தரவு Restore ஆகிறது',
      );

  String get successCardsHeading => _pick(
        'Cards imported',
        'Cards Import කරන ලදී',
        'Cards Import செய்யப்பட்டது',
      );
  String get successBackupHeading => _pick(
        'Backup restored',
        'Backup එක Restore කරන ලදී',
        'Backup Restore செய்யப்பட்டது',
      );
  String get successSafetyPreserved => _pick(
        'Your pre-restore safety backup has been preserved.',
        'Restore කිරීමට පෙර ගත් ආරක්ෂිත Backup එක සුරැකිව ඇත.',
        'Restore-க்கு முந்தைய பாதுகாப்பு Backup சேமிக்கப்பட்டுள்ளது.',
      );

  String get cancel => _pick('Cancel', 'අවලංගු කරන්න', 'ரத்து செய்');
  String get close => _pick('Close', 'වහන්න', 'மூடு');
  String get done => _pick('Done', 'හරි', 'முடிந்தது');
  String get retry => _pick('Retry', 'ආයෙත් උත්සාහ කරන්න', 'மீண்டும் முயற்சி');

  ({String heading, String body}) errorCopy(String code) {
    switch (code) {
      case 'NOT_SIMPLE_AAC_FILE':
        return (
          heading: _pick(
            'This file is not supported',
            'මෙම File එක Support නොකරයි',
            'இந்த File ஆதரிக்கப்படவில்லை',
          ),
          body: _pick(
            'Choose a valid Simple AAC card package or full backup. No existing data was changed.',
            'නිවැරදි Simple AAC Card Package එකක් හෝ සම්පූර්ණ Backup එකක් තෝරන්න. දැනට ඇති දත්ත වෙනස් නොවීය.',
            'சரியான Simple AAC Card Package அல்லது முழு Backup-ஐத் தேர்ந்தெடுக்கவும். எந்தத் தரவும் மாற்றப்படவில்லை.',
          ),
        );
      case 'CORRUPTED_ARCHIVE':
        return (
          heading: _pick(
            'This file is damaged',
            'මෙම File එකට හානි වී ඇත',
            'இந்த File சேதமடைந்துள்ளது',
          ),
          body: _pick(
            'Ask the sender for a new copy or export it again. No existing data was changed.',
            'යවපු කෙනාගෙන් අලුත් Copy එකක් ඉල්ලන්න හෝ ආයෙත් Export කරන්න. දැනට ඇති දත්ත වෙනස් නොවීය.',
            'அனுப்புநரிடம் புதிய Copy கேட்கவும் அல்லது மீண்டும் Export செய்யவும். எந்தத் தரவும் மாற்றப்படவில்லை.',
          ),
        );
      case 'INCOMPLETE_OR_READ_FAILED':
        return (
          heading: _pick(
            'File download is incomplete',
            'File එක සම්පූර්ණයෙන් Download වී නැත',
            'File Download முழுமையடையவில்லை',
          ),
          body: _pick(
            'Download the entire file and open or share it again.',
            'සම්පූර්ණ File එකම Download කර ආයෙත් Open හෝ Share කරන්න.',
            'முழு File-ஐயும் Download செய்து மீண்டும் Open அல்லது Share செய்யவும்.',
          ),
        );
      case 'OFFLINE_REMOTE_FILE':
        return (
          heading: _pick(
            'File unavailable offline',
            'Offline විට File එක ගන්න බැහැ',
            'Offline-இல் File கிடைக்கவில்லை',
          ),
          body: _pick(
            'Download it first while connected to the internet, then share or open it again.',
            'Internet තියෙන වෙලාවක මුලින් Download කරලා ආයෙත් Share හෝ Open කරන්න.',
            'Internet இருக்கும்போது முதலில் Download செய்து மீண்டும் Share அல்லது Open செய்யவும்.',
          ),
        );
      case 'PERMISSION_DENIED':
      case 'FILE_UNAVAILABLE':
      case 'UNSUPPORTED_URI_SCHEME':
      case 'READ_FAILED':
        return (
          heading: _pick(
            'File unavailable',
            'File එක ලබාගන්න බැහැ',
            'File கிடைக்கவில்லை',
          ),
          body: _pick(
            'The source app could not provide access. Open or share the file again from its source app.',
            'අනෙක් App එකෙන් File එකට අවසර ලැබුණේ නැහැ. එම App එකෙන් ආයෙත් Open හෝ Share කරන්න.',
            'மற்ற App-இலிருந்து File-க்கு அனுமதி கிடைக்கவில்லை. அந்த App-இலிருந்து மீண்டும் Open அல்லது Share செய்யவும்.',
          ),
        );
      case 'FILE_TOO_LARGE':
      case 'UNSAFE_EXPANSION':
        return (
          heading: _pick(
            'This file is too large to import safely',
            'මෙම File එක ආරක්ෂිතව Import කිරීමට ඉතා විශාලයි',
            'இந்த File பாதுகாப்பாக Import செய்ய முடியாத அளவு பெரியது',
          ),
          body: _pick(
            'Try a smaller export or use a device with more available memory.',
            'කුඩා Export එකක් උත්සාහ කරන්න හෝ වැඩි Memory ඇති Device එකක් භාවිතා කරන්න.',
            'சிறிய Export-ஐ முயற்சிக்கவும் அல்லது அதிக Memory உள்ள Device-ஐப் பயன்படுத்தவும்.',
          ),
        );
      case 'INSUFFICIENT_STORAGE':
        return (
          heading: _pick(
            'Not enough storage',
            'Storage ඉඩ මදි',
            'போதுமான Storage இல்லை',
          ),
          body: _pick(
            'Free some device storage and try again.',
            'Device එකේ ඉඩ ටිකක් හිස් කර ආයෙත් උත්සාහ කරන්න.',
            'Device Storage-இல் சிறிது இடத்தை காலி செய்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
      case 'UNSUPPORTED_VERSION':
        return (
          heading: _pick(
            'This backup needs a different app version',
            'මෙම Backup එකට වෙනත් App Version එකක් අවශ්‍යයි',
            'இந்த Backup-க்கு வேறு App Version தேவை',
          ),
          body: _pick(
            'Update Simple AAC or obtain a compatible export.',
            'Simple AAC Update කරන්න හෝ ගැළපෙන Export එකක් ගන්න.',
            'Simple AAC-ஐ Update செய்யவும் அல்லது பொருந்தக்கூடிய Export-ஐப் பெறவும்.',
          ),
        );
      case 'UNSAFE_ARCHIVE':
        return (
          heading: _pick(
            'This file cannot be imported safely',
            'මෙම File එක ආරක්ෂිතව Import කරන්න බැහැ',
            'இந்த File-ஐப் பாதுகாப்பாக Import செய்ய முடியாது',
          ),
          body: _pick(
            'Export a fresh package from Simple AAC. No existing data was changed.',
            'Simple AAC වෙතින් අලුත් Package එකක් Export කරන්න. දැනට ඇති දත්ත වෙනස් නොවීය.',
            'Simple AAC-இலிருந்து புதிய Package-ஐ Export செய்யவும். எந்தத் தரவும் மாற்றப்படவில்லை.',
          ),
        );
      case 'CAREGIVER_CANCELLED':
        return (
          heading: _pick(
            'Import cancelled',
            'Import එක අවලංගු කළා',
            'Import ரத்து செய்யப்பட்டது',
          ),
          body: _pick(
            'No import was applied.',
            'කිසිම දෙයක් Import වුණේ නැහැ.',
            'எதுவும் Import செய்யப்படவில்லை.',
          ),
        );
      case 'CONCURRENT_OPERATION':
        return (
          heading: _pick(
            'Another import is in progress',
            'වෙනත් Import එකක් දැනටමත් සිදු වෙමින් පවතී',
            'மற்றொரு Import நடந்து கொண்டிருக்கிறது',
          ),
          body: _pick(
            'Finish or safely cancel the current operation first.',
            'මුලින් දැනට යන වැඩේ අවසන් කරන්න හෝ අවලංගු කරන්න.',
            'முதலில் தற்போதைய செயல்முறையை முடிக்கவும் அல்லது ரத்து செய்யவும்.',
          ),
        );
      case 'MULTIPLE_FILES_NOT_SUPPORTED':
        return (
          heading: _pick(
            'Select one file at a time',
            'එක වරකට එක File එකක් පමණක් තෝරන්න',
            'ஒரு நேரத்தில் ஒரு File மட்டும் தேர்ந்தெடுக்கவும்',
          ),
          body: _pick(
            'Share one Simple AAC file and try again.',
            'එක Simple AAC File එකක් Share කර ආයෙත් උත්සාහ කරන්න.',
            'ஒரு Simple AAC File-ஐ மட்டும் Share செய்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
      case 'SAFETY_SNAPSHOT_FAILED':
        return (
          heading: _pick(
            'Could not create a safety backup',
            'ආරක්ෂිත Backup එක හදන්න බැරි වුණා',
            'பாதுகாப்பு Backup உருவாக்க முடியவில்லை',
          ),
          body: _pick(
            'Restore was not started. Free storage or try again.',
            'Restore එක පටන් ගත්තේ නැහැ. Storage හිස් කර ආයෙත් උත්සාහ කරන්න.',
            'Restore தொடங்கப்படவில்லை. Storage-ஐ காலி செய்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
      case 'RESTORE_FAILED_PRESERVED':
        return (
          heading: _pick(
            'Restore could not be completed',
            'Restore එක සම්පූර්ණ කරන්න බැරි වුණා',
            'Restore முடிக்க முடியவில்லை',
          ),
          body: _pick(
            'Your original board data was preserved.',
            'ඔයාගේ මුල් Board දත්ත එලෙසම සුරැකිව ඇත.',
            'உங்கள் அசல் Board தரவு பாதுகாப்பாக உள்ளது.',
          ),
        );
      default:
        return (
          heading: _pick(
            'Could not import file',
            'File එක Import කරන්න බැරි වුණා',
            'File-ஐ Import செய்ய முடியவில்லை',
          ),
          body: _pick(
            'Choose a valid Simple AAC card package or full backup and try again.',
            'නිවැරදි Simple AAC Card Package එකක් හෝ සම්පූර්ණ Backup එකක් තෝරා ආයෙත් උත්සාහ කරන්න.',
            'சரியான Simple AAC Card Package அல்லது முழு Backup-ஐத் தேர்ந்தெடுத்து மீண்டும் முயற்சிக்கவும்.',
          ),
        );
    }
  }
}
