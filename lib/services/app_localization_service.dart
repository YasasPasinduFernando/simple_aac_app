import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages independent App Language (UI) and Board Language (cards, TTS,
/// Feature Tips) preferences with zero-loss upgrade migration.
class AppLocalization {
  AppLocalization._();

  static const String prefAppLanguage = 'app_language';
  static const String prefBoardLanguage = 'language';
  static const List<String> supportedLanguages = ['en', 'si', 'ta'];

  static final ValueNotifier<String> appLanguageNotifier =
      ValueNotifier<String>('en');
  static final ValueNotifier<String> boardLanguageNotifier =
      ValueNotifier<String>('en');

  static String get appLanguage => appLanguageNotifier.value;
  static String get boardLanguage => boardLanguageNotifier.value;

  static String normalize(String? raw) {
    final code = raw?.trim().toLowerCase();
    if (code == 'si' || code == 'ta' || code == 'en') {
      return code!;
    }
    return 'en';
  }

  /// Native-script display name, identical regardless of current App Language.
  static String nativeDisplayName(String code) => switch (normalize(code)) {
        'si' => 'සිංහල',
        'ta' => 'தமிழ்',
        _ => 'English',
      };

  /// Loads persisted preferences idempotently.
  /// - Upgrades from v1.x/v2.0.x keep existing `'language'` as Board Language
  ///   and default `'app_language'` to `'en'` without modifying user data.
  static Future<void> init([SharedPreferences? providedPrefs]) async {
    final prefs = providedPrefs ?? await SharedPreferences.getInstance();
    final appLang = normalize(prefs.getString(prefAppLanguage));
    final boardLang = normalize(prefs.getString(prefBoardLanguage));
    if (appLanguageNotifier.value != appLang) {
      appLanguageNotifier.value = appLang;
    }
    if (boardLanguageNotifier.value != boardLang) {
      boardLanguageNotifier.value = boardLang;
    }
  }

  static Future<void> setAppLanguage(
    String code, {
    SharedPreferences? providedPrefs,
  }) async {
    final normalized = normalize(code);
    appLanguageNotifier.value = normalized;
    final prefs = providedPrefs ?? await SharedPreferences.getInstance();
    await prefs.setString(prefAppLanguage, normalized);
  }

  static Future<void> setBoardLanguage(
    String code, {
    SharedPreferences? providedPrefs,
  }) async {
    final normalized = normalize(code);
    boardLanguageNotifier.value = normalized;
    final prefs = providedPrefs ?? await SharedPreferences.getInstance();
    await prefs.setString(prefBoardLanguage, normalized);
  }

  @visibleForTesting
  static void setForTesting({
    String appLanguage = 'en',
    String boardLanguage = 'en',
  }) {
    appLanguageNotifier.value = normalize(appLanguage);
    boardLanguageNotifier.value = normalize(boardLanguage);
  }
}

/// Centralized offline trilingual UI string catalogue using semantic keys.
/// Uses natural conversational Sri Lankan Sinhala and Tamil with familiar
/// English technical terms (App, Board, Card, Settings, Backup, Restore, PIN,
/// Google Drive, Nearby Sharing, Screen Lock, GIF, Video, Dark Mode, TTS, AI).
class AppStrings {
  final String lang;
  AppStrings(String rawLang) : lang = AppLocalization.normalize(rawLang);

  static AppStrings of(String lang) => AppStrings(lang);
  static AppStrings get current => AppStrings(AppLocalization.appLanguage);

  String t(String key, [Map<String, String> params = const {}]) {
    final map = switch (lang) {
      'si' => _si,
      'ta' => _ta,
      _ => _en,
    };
    var template = map[key] ?? _en[key] ?? key;
    if (params.isNotEmpty) {
      params.forEach((k, v) {
        template = template.replaceAll('{$k}', v);
      });
    }
    return template;
  }

  static Set<String> get allKeys => _en.keys.toSet();

  static bool hasKeyInLocale(String key, String locale) {
    return switch (locale) {
      'si' => _si.containsKey(key),
      'ta' => _ta.containsKey(key),
      _ => _en.containsKey(key),
    };
  }

  static String? rawTemplate(String key, String locale) {
    return switch (locale) {
      'si' => _si[key],
      'ta' => _ta[key],
      _ => _en[key],
    };
  }

  static const Map<String, String> _en = {
    // General & actions
    'app.title': 'Simple AAC',
    'app.subtitle': 'Simple AAC Sri Lanka',
    'common.settings': 'Settings',
    'common.save': 'Save',
    'common.apply': 'Apply',
    'common.cancel': 'Cancel',
    'common.done': 'Done',
    'common.close': 'Close',
    'common.back': 'Back',
    'common.continue': 'Continue',
    'common.retry': 'Retry',
    'common.reset': 'Reset',
    'common.enable': 'Enable',
    'common.disable': 'Disable',
    'common.loading': 'Loading...',
    'common.pleaseWait': 'Please wait',
    'common.recommended': 'Recommended',
    'common.optional': 'Optional',
    'common.livePreview': 'Live Preview',
    'common.off': 'Off',
    'common.on': 'On',
    'common.delete': 'Delete',
    'common.clear': 'Clear',
    'common.moveUp': 'Move Up',
    'common.home': 'Home',
    'common.ok': 'OK',
    'common.yes': 'Yes',
    'common.no': 'No',
    'common.search': 'Search',
    'common.view': 'View',
    'common.undo': 'Undo',
    'common.versionLabel': 'Version {version}',

    // Language settings
    'settings.section.language': 'Language',
    'settings.appLanguage': 'App Language',
    'settings.appLanguage.subtitle': 'Language for settings, menus and dialogs',
    'settings.appLanguage.dialogTitle': 'App Language',
    'settings.appLanguage.dialogSubtitle': 'Choose language for menus, settings & dialogs',
    'settings.appLanguage.alsoChangeBoard': 'Also change Board Language',
    'settings.boardLanguage': 'Board Language',
    'settings.boardLanguage.subtitle': 'Language for cards, speech and Feature Tips',
    'settings.boardLanguage.dialogTitle': 'Board Language',
    'settings.boardLanguage.dialogSubtitle': 'Language for cards, TTS voice & Feature Tips',
    'settings.selectLanguage': 'Select language',
    'settings.lang.en.desc': 'English',
    'settings.lang.si.desc': 'සිංහල (Sinhala)',
    'settings.lang.ta.desc': 'தமிழ் (Tamil)',

    // Settings drawer sections & items
    'settings.section.boardVoice': 'Board & Voice',
    'settings.section.appearance': 'Appearance & Layout',
    'settings.section.accessibility': 'Accessibility',
    'settings.section.safety': 'Safety & Protection',
    'settings.section.backupSharing': 'Backup & Sharing',
    'settings.section.help': 'Help & Guides',
    'settings.section.about': 'About',
    'settings.editMode': 'Edit Mode',
    'settings.editMode.subtitle': 'Add, edit, or reorder cards',
    'settings.offlineSpeech': 'Offline Speech Test',
    'settings.category': 'Category',
    'settings.gridColumns': 'Grid Columns',
    'settings.gridColumns.subtitle': '{count} columns',
    'settings.visibleCards': 'Visible Cards Count',
    'settings.orientation': 'Orientation',
    'settings.darkMode': 'Dark Mode',
    'settings.darkMode.subtitle': 'Low-glare dark theme',
    'settings.fullScreen': 'Full Screen Mode',
    'settings.fullScreen.subtitle': 'Hide status & navigation bars',
    'settings.keepScreenOn': 'Keep Screen On',
    'settings.keepScreenOn.subtitle': 'Prevent screen sleep during use',
    'settings.primaryColor': 'Primary App Colour',
    'settings.cardColor': 'Card Colour',
    'settings.textSize': 'Text Size',
    'settings.ttsBar': 'TTS Bar Settings',
    'settings.ttsBar.show': 'Show Sentence Bar',
    'settings.ttsBar.showDelete': 'Show Delete Button',
    'settings.ttsBar.showDelete.subtitle': 'Remove last tapped word card',
    'settings.ttsBar.showClear': 'Show Clear Button',
    'settings.ttsBar.showClear.subtitle': 'Clear entire sentence bar',
    'settings.ttsBar.hideBar': 'Hide Bar',
    'settings.caregiverLock': 'Caregiver Lock',
    'settings.exportBackup': 'Export Backup',
    'settings.exportBackup.subtitle': 'Save cards and audio to Downloads',
    'settings.importRestore': 'Import Restore',
    'settings.importRestore.subtitle': 'Restore board from zip backup',
    'settings.googleDriveBackup': 'Google Drive Backup',
    'settings.googleDriveBackup.subtitle': 'Back up or restore with your Google account',
    'settings.importSharedCards': 'Import Shared Cards',
    'settings.importSharedCards.subtitle': 'Safely add cards or folders shared from another device.',
    'settings.receiveNearby': 'Receive Nearby',
    'settings.receiveNearby.subtitle': 'Connect directly to receive cards or backup offline',
    'settings.starterPack': 'Starter Pack',
    'settings.recycleBin': 'Recycle Bin',
    'settings.resetSettings': 'Reset Settings',
    'settings.resetSettings.subtitle': 'Resets grid size, colours, language & layout to defaults.',
    'settings.appPermissions': 'App Permissions',
    'settings.appPermissions.subtitle': 'Check or grant Camera & Mic access',
    'settings.interactiveGuide': 'Interactive App Guide',
    'settings.interactiveGuide.subtitle': 'Replay step-by-step walkthrough anytime',
    'settings.featureGuides': 'Feature Guides',
    'settings.featureGuides.subtitle': 'PIN, Backup, Permissions & Privacy',
    'settings.showTipsStartup': 'Show Tips on Startup',
    'settings.showTipsStartup.subtitle': 'Show one helpful feature tip per session',
    'settings.featureTips': 'Feature Tips',
    'settings.featureTips.subtitle': 'Browse offline tips & shortcuts anytime',
    'settings.about': 'About Simple AAC',
    'settings.colorVision': 'Color Vision Accessibility',
    'settings.onlineFeatures': 'Online Features',

    // Board & TTS bar
    'board.ttsHint': 'Tap cards to build a sentence...',
    'board.pinned': 'Pinned',
    'board.pin': 'Pin',
    'board.screenLocked': 'Screen is locked',
    'board.pressHoldUnpin': 'Press and hold to unpin',
    'board.unlockTitle': 'Unlock Board',
    'board.unlockReason': 'Confirm screen lock to unpin communication board',
    'board.noCardsFound': 'No cards found',
    'board.movedCard': '{card} moved to {dest}',
    'board.voiceError': 'Device offline voice not installed for this language. Check Settings → Offline Speech Test.',

    // Card Editor
    'card.add.title': 'Add Card',
    'card.addNew': 'Add New',
    'card.createNew.title': 'Create New Card',
    'card.edit.title': 'Edit Card',
    'card.save.title': 'Save Card',
    'card.delete.title': 'Delete Card',
    'card.createFolder': 'Create Folder',
    'card.editFolder': 'Edit Folder',
    'card.move': 'Move Card',
    'card.label.en': 'English Label',
    'card.label.si': 'Sinhala Label',
    'card.label.ta': 'Tamil Label',
    'card.category': 'Category',
    'card.type': 'Card Type',
    'card.type.word': 'Word Card',
    'card.type.folder': 'Folder',
    'card.type.folderCard': 'Folder Card',
    'card.gallery': 'Gallery',
    'card.camera': 'Camera',
    'card.searchImages': 'Search Images',
    'card.objectDetection': 'Smart Object Detection',
    'card.voiceOptional': 'Voice Recording (Optional)',
    'card.recordVoice': 'Record Voice',
    'card.playRecording': 'Play Recording',
    'card.stopRecording': 'Stop Recording',
    'card.gifVideo': 'GIF / Short Video (Max 30s)',

    // Backup & Sharing
    'backup.export.title': 'Export Backup',
    'backup.import.title': 'Import / Restore',
    'backup.local': 'Local Backup',
    'backup.drive': 'Google Drive Backup',
    'backup.drive.connect': 'Connect Google Drive',
    'backup.drive.switchAccount': 'Switch Account',
    'backup.drive.disconnect': 'Disconnect Account',
    'backup.create': 'Create Backup',
    'backup.restore': 'Restore Backup',
    'backup.completed': 'Backup completed',
    'backup.failed': 'Backup failed',
    'backup.selectFile': 'Select a backup file',
    'sharing.shareCards': 'Share Cards',
    'sharing.shareFolder': 'Share Folder',
    'sharing.nearby': 'Share Nearby',
    'sharing.nearby.devices': 'Devices nearby',
    'sharing.nearby.scanAgain': 'Scan again',
    'sharing.nearby.scanning': 'Scanning nearby...',
    'sharing.importShared': 'Import Shared Cards',
    'sharing.unsupportedFile': 'Unsupported file format',
    'sharing.internetRequired': 'Internet connection required',

    // Caregiver Lock
    'caregiver.title': 'Caregiver Lock',
    'caregiver.enable': 'Enable Caregiver Lock',
    'caregiver.disable': 'Disable Caregiver Lock',
    'caregiver.manage': 'Manage Caregiver Lock',
    'caregiver.currentMethod': 'Current method',
    'caregiver.createPin': 'Create caregiver PIN',
    'caregiver.useScreenLock': 'Use phone screen lock',
    'caregiver.enterPin': 'Enter your 4-digit PIN',
    'caregiver.confirmPin': 'Confirm caregiver PIN',
    'caregiver.changePin': 'Change caregiver PIN',
    'caregiver.forgotPin': 'Forgot PIN?',
    'caregiver.resetPin': 'Reset caregiver PIN',
    'caregiver.pin.incorrect': 'Incorrect PIN. Try again.',
    'caregiver.pin.tooMany': 'Too many attempts',
    'caregiver.pin.cooldown': 'Try again in {seconds}s',
    'caregiver.noScreenLock': 'No screen lock set',
    'caregiver.setupScreenLock': 'Set up screen lock',
    'caregiver.dataSafeNotice': 'Your cards and recordings will not be deleted.',
  };

  static const Map<String, String> _si = {
    // General & actions
    'app.title': 'Simple AAC',
    'app.subtitle': 'Simple AAC Sri Lanka',
    'common.settings': 'Settings',
    'common.save': 'Save කරන්න',
    'common.apply': 'Apply කරන්න',
    'common.cancel': 'අවලංගු කරන්න',
    'common.done': 'හරි',
    'common.close': 'වහන්න',
    'common.back': 'ආපසු',
    'common.continue': 'ඉදිරියට යන්න',
    'common.retry': 'නැවත උත්සාහ කරන්න',
    'common.reset': 'Reset කරන්න',
    'common.enable': 'On කරන්න',
    'common.disable': 'Off කරන්න',
    'common.loading': 'Load වෙමින්...',
    'common.pleaseWait': 'මොහොතක් ඉන්න',
    'common.recommended': 'නිර්දේශිතයි',
    'common.optional': 'අවශ්‍ය නම්',
    'common.livePreview': 'Live Preview',
    'common.off': 'Off',
    'common.on': 'On',
    'common.delete': 'මකන්න',
    'common.clear': 'Clear',
    'common.moveUp': 'ඉහළ Folder එකට ගෙනියන්න',
    'common.home': 'මුල් පිටුව',
    'common.ok': 'හරි',
    'common.yes': 'ඔව්',
    'common.no': 'නැහැ',
    'common.search': 'සොයන්න',
    'common.view': 'බලන්න',
    'common.undo': 'පෙරට',
    'common.versionLabel': 'Version {version}',

    // Language settings
    'settings.section.language': 'භාෂාව',
    'settings.appLanguage': 'App එකේ භාෂාව',
    'settings.appLanguage.subtitle': 'Settings, Menus සහ Dialogs වල භාෂාව',
    'settings.appLanguage.dialogTitle': 'App එකේ භාෂාව',
    'settings.appLanguage.dialogSubtitle': 'Settings, Menus සහ Dialogs සඳහා භාෂාව තෝරන්න',
    'settings.appLanguage.alsoChangeBoard': 'Board එකේ භාෂාවත් වෙනස් කරන්න',
    'settings.boardLanguage': 'Board එකේ භාෂාව',
    'settings.boardLanguage.subtitle': 'Cards, කථනය (TTS) සහ Tips වල භාෂාව',
    'settings.boardLanguage.dialogTitle': 'Board එකේ භාෂාව',
    'settings.boardLanguage.dialogSubtitle': 'Cards, Voice සහ Feature Tips සඳහා භාෂාව',
    'settings.selectLanguage': 'භාෂාව තෝරන්න',
    'settings.lang.en.desc': 'English',
    'settings.lang.si.desc': 'සිංහල',
    'settings.lang.ta.desc': 'தமிழ்',

    // Settings drawer sections & items
    'settings.section.boardVoice': 'Board සහ Voice',
    'settings.section.appearance': 'පෙනුම සහ සැකැස්ම',
    'settings.section.accessibility': 'පහසුකම් (Accessibility)',
    'settings.section.safety': 'ආරක්ෂාව',
    'settings.section.backupSharing': 'Backup සහ Sharing',
    'settings.section.help': 'උදව් සහ මගපෙන්වීම්',
    'settings.section.about': 'App එක ගැන',
    'settings.editMode': 'Edit Mode',
    'settings.editMode.subtitle': 'අලුත් කාඩ් දාන්න, Edit කරන්න හෝ මාරු කරන්න',
    'settings.offlineSpeech': 'Offline Speech Test',
    'settings.category': 'කාණ්ඩය',
    'settings.gridColumns': 'Grid Columns',
    'settings.gridColumns.subtitle': 'තීරු {count}',
    'settings.visibleCards': 'පෙන්වන කාඩ්',
    'settings.orientation': 'තිරයේ දිශාව (Orientation)',
    'settings.darkMode': 'Dark Mode',
    'settings.darkMode.subtitle': 'ඇසට පහසු අඳුරු පෙනුම',
    'settings.fullScreen': 'Full Screen Mode',
    'settings.fullScreen.subtitle': 'Status සහ Navigation Bars හංගන්න',
    'settings.keepScreenOn': 'Screen එක On එකේ තියාගන්න',
    'settings.keepScreenOn.subtitle': 'භාවිතා කරන විට Screen එක නිවෙන්නේ නැත',
    'settings.primaryColor': 'App එකේ ප්‍රධාන පාට',
    'settings.cardColor': 'කාඩ් එකේ පාට',
    'settings.textSize': 'අකුරු Size එක',
    'settings.ttsBar': 'TTS Bar Settings',
    'settings.ttsBar.show': 'Sentence Bar එක පෙන්වන්න',
    'settings.ttsBar.showDelete': 'Delete Button එක පෙන්වන්න',
    'settings.ttsBar.showDelete.subtitle': 'අන්තිමට ඔබපු කාඩ් එක ඉවත් කරන්න',
    'settings.ttsBar.showClear': 'Clear Button එක පෙන්වන්න',
    'settings.ttsBar.showClear.subtitle': 'Sentence Bar එකේ සියලු කාඩ් ඉවත් කරන්න',
    'settings.ttsBar.hideBar': 'Bar එක හංගන්න',
    'settings.caregiverLock': 'Caregiver Lock',
    'settings.exportBackup': 'Backup එකක් ගන්න',
    'settings.exportBackup.subtitle': 'කාඩ් සහ Recordings Downloads වලට Save කරන්න',
    'settings.importRestore': 'Backup එක Restore කරන්න',
    'settings.importRestore.subtitle': 'Backup File එකකින් නැවත ලබාගන්න',
    'settings.googleDriveBackup': 'Google Drive Backup',
    'settings.googleDriveBackup.subtitle': 'ඔයාගේ Google Account එකෙන් Backup හෝ Restore කරන්න',
    'settings.importSharedCards': 'Share කරපු කාඩ් Import කරන්න',
    'settings.importSharedCards.subtitle': 'වෙන Device එකකින් Share කරපු කාඩ් හෝ Folders එකතු කරන්න',
    'settings.receiveNearby': 'ළඟ Device එකකින් ගන්න',
    'settings.receiveNearby.subtitle': 'Internet නැතිව ළඟ Device එකකින් කාඩ් හෝ Backup ගන්න',
    'settings.starterPack': 'Starter Pack',
    'settings.recycleBin': 'Recycle Bin',
    'settings.resetSettings': 'Settings Reset කරන්න',
    'settings.resetSettings.subtitle': 'Grid, පාට, භාෂාව සහ සැකසුම් මුල් තත්ත්වයට ගනී',
    'settings.appPermissions': 'App Permissions',
    'settings.appPermissions.subtitle': 'Camera සහ Mic අවසර පරීක්ෂා කරන්න',
    'settings.interactiveGuide': 'App මගපෙන්වීම (Guide)',
    'settings.interactiveGuide.subtitle': 'පියවරෙන් පියවර උදව් නැවත බලන්න',
    'settings.featureGuides': 'Feature Guides',
    'settings.featureGuides.subtitle': 'PIN, Backup, Permissions සහ Privacy ගැන',
    'settings.showTipsStartup': 'ආරම්භයේදී Tips පෙන්වන්න',
    'settings.showTipsStartup.subtitle': 'App එක අරින විට ප්‍රයෝජනවත් Tip එකක් පෙන්වන්න',
    'settings.featureTips': 'භාවිතයට Tips',
    'settings.featureTips.subtitle': 'ඕනෑම වෙලාවක Tips සහ කෙටිමං බලන්න',
    'settings.about': 'Simple AAC ගැන',
    'settings.colorVision': 'Color Vision Accessibility',
    'settings.onlineFeatures': 'Online පහසුකම්',

    // Board & TTS bar
    'board.ttsHint': 'වාක්‍යයක් හදන්න කාඩ් ඔබන්න...',
    'board.pinned': 'Pinned',
    'board.pin': 'Pin කරන්න',
    'board.screenLocked': 'Screen එක Lock කර ඇත',
    'board.pressHoldUnpin': 'Unpin කිරීමට ඔබාගෙන සිටින්න',
    'board.unlockTitle': 'Board එක Unlock කරන්න',
    'board.unlockReason': 'Board එක Unpin කිරීමට Lock එක තහවුරු කරන්න',
    'board.noCardsFound': 'කාඩ් හමු වුණේ නැහැ',
    'board.movedCard': '{card} {dest} වෙත ගෙන යන ලදී',
    'board.voiceError': 'මෙම භාෂාවට Offline Voice එක Install කර නැත. Settings → Offline Speech Test බලන්න.',

    // Card Editor
    'card.add.title': 'අලුත් කාඩ් එකක් දාන්න',
    'card.addNew': 'අලුත් එකක්',
    'card.createNew.title': 'අලුත් කාඩ් එකක් හදන්න',
    'card.edit.title': 'කාඩ් එක Edit කරන්න',
    'card.save.title': 'කාඩ් එක Save කරන්න',
    'card.delete.title': 'කාඩ් එක මකන්න',
    'card.createFolder': 'Folder එකක් හදන්න',
    'card.editFolder': 'Folder එක Edit කරන්න',
    'card.move': 'කාඩ් එක වෙන තැනකට ගෙනියන්න',
    'card.label.en': 'English නම',
    'card.label.si': 'සිංහල නම',
    'card.label.ta': 'දෙමළ නම',
    'card.category': 'කාණ්ඩය',
    'card.type': 'කාඩ් වර්ගය',
    'card.type.word': 'වචන කාඩ් එක',
    'card.type.folder': 'Folder එක',
    'card.type.folderCard': 'Folder කාඩ් එක',
    'card.gallery': 'Gallery',
    'card.camera': 'Camera',
    'card.searchImages': 'පින්තූර සොයන්න',
    'card.objectDetection': 'Smart Object Detection',
    'card.voiceOptional': 'Voice Record කිරීම (අවශ්‍ය නම්)',
    'card.recordVoice': 'Voice එක Record කරන්න',
    'card.playRecording': 'Recording එක අහන්න',
    'card.stopRecording': 'Recording එක නවත්වන්න',
    'card.gifVideo': 'GIF / කෙටි Video (තත්පර 30 දක්වා)',

    // Backup & Sharing
    'backup.export.title': 'Backup එකක් ගන්න',
    'backup.import.title': 'Backup එක Restore කරන්න',
    'backup.local': 'Local Backup',
    'backup.drive': 'Google Drive Backup',
    'backup.drive.connect': 'Google Drive Connect කරන්න',
    'backup.drive.switchAccount': 'Account එක මාරු කරන්න',
    'backup.drive.disconnect': 'Account එක Disconnect කරන්න',
    'backup.create': 'Backup එකක් හදන්න',
    'backup.restore': 'Backup එක Restore කරන්න',
    'backup.completed': 'Backup එක සාර්ථකයි',
    'backup.failed': 'Backup එක හදන්න බැරි වුණා',
    'backup.selectFile': 'Backup File එකක් තෝරන්න',
    'sharing.shareCards': 'කාඩ් Share කරන්න',
    'sharing.shareFolder': 'Folder එක Share කරන්න',
    'sharing.nearby': 'ළඟ Device එකකට Share කරන්න',
    'sharing.nearby.devices': 'ළඟ තියෙන Devices',
    'sharing.nearby.scanAgain': 'ආයෙත් Scan කරන්න',
    'sharing.nearby.scanning': 'ළඟ තියෙන Devices සොයමින්...',
    'sharing.importShared': 'Share කරපු කාඩ් Import කරන්න',
    'sharing.unsupportedFile': 'මේ File වර්ගයට Support නැහැ',
    'sharing.internetRequired': 'Internet Connection එකක් අවශ්‍යයි',

    // Caregiver Lock
    'caregiver.title': 'Caregiver Lock',
    'caregiver.enable': 'Caregiver Lock On කරන්න',
    'caregiver.disable': 'Caregiver Lock Off කරන්න',
    'caregiver.manage': 'Caregiver Lock සැකසුම්',
    'caregiver.currentMethod': 'දැනට භාවිතා කරන ක්‍රමය',
    'caregiver.createPin': 'Caregiver PIN එකක් හදන්න',
    'caregiver.useScreenLock': 'Phone එකේ Screen Lock භාවිතා කරන්න',
    'caregiver.enterPin': 'අංක 4ක PIN එක ඇතුළත් කරන්න',
    'caregiver.confirmPin': 'PIN එක නැවත ඇතුළත් කරන්න',
    'caregiver.changePin': 'Caregiver PIN එක වෙනස් කරන්න',
    'caregiver.forgotPin': 'PIN එක අමතකද?',
    'caregiver.resetPin': 'Caregiver PIN එක Reset කරන්න',
    'caregiver.pin.incorrect': 'PIN එක වැරදියි. ආයෙත් උත්සාහ කරන්න.',
    'caregiver.pin.tooMany': 'වැරදි PIN කිහිප වතාවක් ඇතුළත් කර ඇත',
    'caregiver.pin.cooldown': 'තත්පර {seconds}කින් ආයෙත් උත්සාහ කරන්න',
    'caregiver.noScreenLock': 'Phone එකට Screen Lock එකක් දාලා නැහැ',
    'caregiver.setupScreenLock': 'Screen Lock එකක් Setup කරන්න',
    'caregiver.dataSafeNotice': 'ඔයාගේ කාඩ් සහ Recordings මැකෙන්නේ නැහැ.',
  };

  static const Map<String, String> _ta = {
    // General & actions
    'app.title': 'Simple AAC',
    'app.subtitle': 'Simple AAC Sri Lanka',
    'common.settings': 'Settings',
    'common.save': 'Save செய்ய',
    'common.apply': 'Apply செய்ய',
    'common.cancel': 'ரத்து செய்ய',
    'common.done': 'முடிந்தது',
    'common.close': 'மூடவும்',
    'common.back': 'திரும்பவும்',
    'common.continue': 'தொடரவும்',
    'common.retry': 'மீண்டும் முயற்சி செய்யவும்',
    'common.reset': 'Reset செய்ய',
    'common.enable': 'On செய்ய',
    'common.disable': 'Off செய்ய',
    'common.loading': 'Load ஆகிறது...',
    'common.pleaseWait': 'சிறிது நேரம் காத்திருக்கவும்',
    'common.recommended': 'பரிந்துரைக்கப்படுகிறது',
    'common.optional': 'விருப்பத்திற்கேற்ப',
    'common.livePreview': 'Live Preview',
    'common.off': 'Off',
    'common.on': 'On',
    'common.delete': 'நீக்கவும்',
    'common.clear': 'Clear',
    'common.moveUp': 'மேலுள்ள Folder-க்கு நகர்த்தவும்',
    'common.home': 'முகப்பு',
    'common.ok': 'சரி',
    'common.yes': 'ஆம்',
    'common.no': 'இல்லை',
    'common.search': 'தேடவும்',
    'common.view': 'பார்',
    'common.undo': 'செயல்தவிர்',
    'common.versionLabel': 'Version {version}',

    // Language settings
    'settings.section.language': 'மொழி',
    'settings.appLanguage': 'App மொழி',
    'settings.appLanguage.subtitle': 'Settings, Menus மற்றும் Dialogs மொழி',
    'settings.appLanguage.dialogTitle': 'App மொழி',
    'settings.appLanguage.dialogSubtitle': 'Settings, Menus மற்றும் Dialogs-க்கு மொழியைத் தேர்ந்தெடுக்கவும்',
    'settings.appLanguage.alsoChangeBoard': 'Board மொழியையும் மாற்றவும்',
    'settings.boardLanguage': 'Board மொழி',
    'settings.boardLanguage.subtitle': 'Cards, பேச்சு (TTS) மற்றும் Tips மொழி',
    'settings.boardLanguage.dialogTitle': 'Board மொழி',
    'settings.boardLanguage.dialogSubtitle': 'Cards, Voice மற்றும் Feature Tips மொழி',
    'settings.selectLanguage': 'மொழியைத் தேர்வு செய்யுங்கள்',
    'settings.lang.en.desc': 'English',
    'settings.lang.si.desc': 'සිංහල',
    'settings.lang.ta.desc': 'தமிழ்',

    // Settings drawer sections & items
    'settings.section.boardVoice': 'Board மற்றும் Voice',
    'settings.section.appearance': 'தோற்றம் மற்றும் அமைப்பு',
    'settings.section.accessibility': 'அணுகல் வசதிகள்',
    'settings.section.safety': 'பாதுகாப்பு',
    'settings.section.backupSharing': 'Backup மற்றும் Sharing',
    'settings.section.help': 'உதவி மற்றும் வழிகாட்டிகள்',
    'settings.section.about': 'App பற்றி',
    'settings.editMode': 'Edit Mode',
    'settings.editMode.subtitle': 'Cards சேர்க்க, Edit செய்ய அல்லது வரிசைப்படுத்த',
    'settings.offlineSpeech': 'Offline Speech Test',
    'settings.category': 'வகை',
    'settings.gridColumns': 'Grid Columns',
    'settings.gridColumns.subtitle': '{count} நெடுவரிசைகள்',
    'settings.visibleCards': 'காட்டப்படும் Cards',
    'settings.orientation': 'திரை திசை (Orientation)',
    'settings.darkMode': 'Dark Mode',
    'settings.darkMode.subtitle': 'கண்களுக்கு இதமான இருண்ட தோற்றம்',
    'settings.fullScreen': 'Full Screen Mode',
    'settings.fullScreen.subtitle': 'Status மற்றும் Navigation Bars-ஐ மறைக்க',
    'settings.keepScreenOn': 'Screen அணையாமல் வைக்க',
    'settings.keepScreenOn.subtitle': 'பயன்படுத்தும் போது Screen அணையாது',
    'settings.primaryColor': 'App-இன் முக்கிய நிறம்',
    'settings.cardColor': 'Card நிறம்',
    'settings.textSize': 'எழுத்து அளவு',
    'settings.ttsBar': 'TTS Bar Settings',
    'settings.ttsBar.show': 'Sentence Bar-ஐ காட்டவும்',
    'settings.ttsBar.showDelete': 'Delete Button-ஐ காட்டவும்',
    'settings.ttsBar.showDelete.subtitle': 'கடைசியாக அழுத்திய Card-ஐ நீக்கவும்',
    'settings.ttsBar.showClear': 'Clear Button-ஐ காட்டவும்',
    'settings.ttsBar.showClear.subtitle': 'Sentence Bar-ல் உள்ள அனைத்து Cards-ஐ நீக்கவும்',
    'settings.ttsBar.hideBar': 'Bar-ஐ மறைக்க',
    'settings.caregiverLock': 'Caregiver Lock',
    'settings.exportBackup': 'Backup எடுக்க',
    'settings.exportBackup.subtitle': 'Cards மற்றும் Recordings-ஐ Downloads-ல் Save செய்ய',
    'settings.importRestore': 'Backup-ஐ Restore செய்ய',
    'settings.importRestore.subtitle': 'Backup File-ல் இருந்து மீட்டெடுக்க',
    'settings.googleDriveBackup': 'Google Drive Backup',
    'settings.googleDriveBackup.subtitle': 'உங்கள் Google Account மூலம் Backup அல்லது Restore செய்ய',
    'settings.importSharedCards': 'Share செய்த Cards-ஐ Import செய்ய',
    'settings.importSharedCards.subtitle': 'மற்ற Device-ல் இருந்து Share செய்த Cards அல்லது Folders-ஐ சேர்க்க',
    'settings.receiveNearby': 'அருகிலுள்ள Device-ல் இருந்து பெற',
    'settings.receiveNearby.subtitle': 'Internet இல்லாமல் அருகிலுள்ள Device-ல் இருந்து Cards அல்லது Backup பெற',
    'settings.starterPack': 'Starter Pack',
    'settings.recycleBin': 'Recycle Bin',
    'settings.resetSettings': 'Settings Reset செய்ய',
    'settings.resetSettings.subtitle': 'Grid, நிறங்கள், மொழி மற்றும் அமைப்புகளை இயல்புநிலைக்கு மாற்றும்',
    'settings.appPermissions': 'App Permissions',
    'settings.appPermissions.subtitle': 'Camera மற்றும் Mic அனுமதிகளை சரிபார்க்கவும்',
    'settings.interactiveGuide': 'செயல்முறை வழிகாட்டி',
    'settings.interactiveGuide.subtitle': 'படிப்படியான வழிகாட்டியை மீண்டும் பார்க்கவும்',
    'settings.featureGuides': 'Feature Guides',
    'settings.featureGuides.subtitle': 'PIN, Backup, Permissions மற்றும் Privacy',
    'settings.showTipsStartup': 'தொடக்கத்தில் Tips காட்டவும்',
    'settings.showTipsStartup.subtitle': 'App திறக்கும் போது ஒரு பயனுள்ள Tip காட்டவும்',
    'settings.featureTips': 'பயன்பாட்டுக்கான Tips',
    'settings.featureTips.subtitle': 'எப்போது வேண்டுமானாலும் Tips மற்றும் குறுக்குவழிகளை பார்க்கவும்',
    'settings.about': 'Simple AAC பற்றி',
    'settings.colorVision': 'Color Vision Accessibility',
    'settings.onlineFeatures': 'Online வசதிகள்',

    // Board & TTS bar
    'board.ttsHint': 'வாக்கியம் உருவாக்க Cards-ஐ அழுத்தவும்...',
    'board.pinned': 'Pinned',
    'board.pin': 'Pin செய்ய',
    'board.screenLocked': 'திரை பூட்டப்பட்டுள்ளது',
    'board.pressHoldUnpin': 'அன்பின் செய்ய அழுத்திப் பிடிக்கவும்',
    'board.unlockTitle': 'Board-ஐ Unlock செய்ய',
    'board.unlockReason': 'Board-ஐ Unpin செய்ய திரை பூட்டை உறுதிப்படுத்தவும்',
    'board.noCardsFound': 'Cards கிடைக்கவில்லை',
    'board.movedCard': '{card} {dest}-க்கு நகர்த்தப்பட்டது',
    'board.voiceError': 'இந்த மொழிக்கு Offline Voice நிறுவப்படவில்லை. Settings → Offline Speech Test பார்க்கவும்.',

    // Card Editor
    'card.add.title': 'புதிய Card சேர்க்க',
    'card.addNew': 'புதியது சேர்',
    'card.createNew.title': 'புதிய Card உருவாக்க',
    'card.edit.title': 'Card-ஐ Edit செய்ய',
    'card.save.title': 'Card-ஐ Save செய்ய',
    'card.delete.title': 'Card-ஐ நீக்கவும்',
    'card.createFolder': 'Folder உருவாக்க',
    'card.editFolder': 'Folder-ஐ Edit செய்ய',
    'card.move': 'Card-ஐ வேறு இடத்திற்கு நகர்த்தவும்',
    'card.label.en': 'English பெயர்',
    'card.label.si': 'சிங்களப் பெயர்',
    'card.label.ta': 'தமிழ்ப் பெயர்',
    'card.category': 'வகை',
    'card.type': 'Card வகை',
    'card.type.word': 'சொல் Card',
    'card.type.folder': 'Folder',
    'card.type.folderCard': 'Folder Card',
    'card.gallery': 'Gallery',
    'card.camera': 'Camera',
    'card.searchImages': 'படங்களைத் தேடவும்',
    'card.objectDetection': 'Smart Object Detection',
    'card.voiceOptional': 'Voice Record செய்ய (விருப்பம்)',
    'card.recordVoice': 'Voice Record செய்ய',
    'card.playRecording': 'Recording-ஐ கேட்கவும்',
    'card.stopRecording': 'Recording-ஐ நிறுத்தவும்',
    'card.gifVideo': 'GIF / குறுகிய Video (30 விநாடிகள் வரை)',

    // Backup & Sharing
    'backup.export.title': 'Backup எடுக்க',
    'backup.import.title': 'Backup-ஐ Restore செய்ய',
    'backup.local': 'Local Backup',
    'backup.drive': 'Google Drive Backup',
    'backup.drive.connect': 'Google Drive Connect செய்ய',
    'backup.drive.switchAccount': 'Account-ஐ மாற்றவும்',
    'backup.drive.disconnect': 'Account-ஐ Disconnect செய்ய',
    'backup.create': 'Backup உருவாக்க',
    'backup.restore': 'Backup-ஐ Restore செய்ய',
    'backup.completed': 'Backup வெற்றிகரமாக முடிந்தது',
    'backup.failed': 'Backup எடுக்க முடியவில்லை',
    'backup.selectFile': 'Backup File-ஐ தேர்வு செய்யுங்கள்',
    'sharing.shareCards': 'Cards-ஐ Share செய்ய',
    'sharing.shareFolder': 'Folder-ஐ Share செய்ய',
    'sharing.nearby': 'அருகிலுள்ள Device-க்கு Share செய்ய',
    'sharing.nearby.devices': 'அருகிலுள்ள Devices',
    'sharing.nearby.scanAgain': 'மீண்டும் Scan செய்ய',
    'sharing.nearby.scanning': 'அருகிலுள்ள Devices-ஐ தேடுகிறது...',
    'sharing.importShared': 'Share செய்த Cards-ஐ Import செய்ய',
    'sharing.unsupportedFile': 'இந்த File வகைக்கு Support இல்லை',
    'sharing.internetRequired': 'Internet Connection தேவை',

    // Caregiver Lock
    'caregiver.title': 'Caregiver Lock',
    'caregiver.enable': 'Caregiver Lock On செய்ய',
    'caregiver.disable': 'Caregiver Lock Off செய்ய',
    'caregiver.manage': 'Caregiver Lock அமைப்புகள்',
    'caregiver.currentMethod': 'தற்போதைய முறை',
    'caregiver.createPin': 'Caregiver PIN உருவாக்க',
    'caregiver.useScreenLock': 'Phone Screen Lock-ஐ பயன்படுத்தவும்',
    'caregiver.enterPin': '4 இலக்க PIN-ஐ உள்ளிடவும்',
    'caregiver.confirmPin': 'PIN-ஐ மீண்டும் உள்ளிடவும்',
    'caregiver.changePin': 'Caregiver PIN-ஐ மாற்றவும்',
    'caregiver.forgotPin': 'PIN மறந்துவிட்டதா?',
    'caregiver.resetPin': 'Caregiver PIN-ஐ Reset செய்ய',
    'caregiver.pin.incorrect': 'தவறான PIN. மீண்டும் முயற்சி செய்யவும்.',
    'caregiver.pin.tooMany': 'பலமுறை தவறான PIN உள்ளிடப்பட்டுள்ளது',
    'caregiver.pin.cooldown': '{seconds} விநாடிகளுக்குப் பிறகு முயற்சி செய்யவும்',
    'caregiver.noScreenLock': 'Phone-ல் Screen Lock அமைக்கப்படவில்லை',
    'caregiver.setupScreenLock': 'Screen Lock அமைக்கவும்',
    'caregiver.dataSafeNotice': 'உங்கள் Cards மற்றும் Recordings நீக்கப்படாது.',
  };
}
