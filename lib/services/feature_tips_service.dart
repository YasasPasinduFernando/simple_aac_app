import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum FeatureTipActionType {
  openSearch,
  openGridSize,
  openColorVision,
  openStarterPack,
  openRecycleBin,
  openSettings,
}

class FeatureTip {
  final String id;
  final IconData icon;
  final Color accentColor;
  final String titleEn;
  final String titleSi;
  final String titleTa;
  final String bodyEn;
  final String bodySi;
  final String bodyTa;
  final FeatureTipActionType? actionType;

  const FeatureTip({
    required this.id,
    required this.icon,
    required this.accentColor,
    required this.titleEn,
    required this.titleSi,
    required this.titleTa,
    required this.bodyEn,
    required this.bodySi,
    required this.bodyTa,
    this.actionType,
  });

  String title(String lang) => switch (lang) {
        'si' => titleSi,
        'ta' => titleTa,
        _ => titleEn,
      };

  String body(String lang) => switch (lang) {
        'si' => bodySi,
        'ta' => bodyTa,
        _ => bodyEn,
      };
}

class FeatureTipsService {
  FeatureTipsService._();
  static final FeatureTipsService instance = FeatureTipsService._();

  static const String prefShowStartupTips = 'show_startup_tips';
  static const String prefLastTipIndex = 'last_startup_tip_index';

  bool _showStartupTips = true;
  int _lastTipIndex = -1;
  bool _sessionConsumed = false;
  bool _dragNavigationHintShownThisSession = false;
  bool _loaded = false;

  bool get showStartupTips => _showStartupTips;
  int get lastTipIndex => _lastTipIndex;
  bool get hasSessionConsumed => _sessionConsumed;
  bool get canShowDragNavigationHint =>
      _showStartupTips && !_dragNavigationHintShownThisSession;

  void markDragNavigationHintShown() {
    _dragNavigationHintShownThisSession = true;
  }

  static const List<FeatureTip> catalogue = [
    FeatureTip(
      id: 'sentence_bar_speak',
      icon: Icons.record_voice_over_rounded,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Build & Speak Sentences',
      titleSi: 'වාක්‍ය හදලා කතා කරන්න',
      titleTa: 'வாக்கியங்களை உருவாக்கிப் பேசுங்கள்',
      bodyEn:
          'Tap cards to add words to the Sentence Bar, then tap Speak. Use Delete for the last word or Clear to start fresh.',
      bodySi:
          'Sentence Bar එකට වචන දාන්න කාඩ් ඔබලා Speak ඔබන්න. අන්තිම වචනය මකන්න Delete හෝ ඔක්කොම අයින් කරන්න Clear ඔබන්න.',
      bodyTa:
          'Sentence Bar இல் சொற்களைச் சேர்க்க Cards தட்டி Speak அழுத்தவும். கடைசி சொல்லை நீக்க Delete அல்லது அனைத்தையும் நீக்க Clear பயன்படுத்தவும்.',
    ),
    FeatureTip(
      id: 'offline_multilingual_speech',
      icon: Icons.translate_rounded,
      accentColor: Color(0xFF0D9488),
      titleEn: 'English, Sinhala & Tamil Speech',
      titleSi: 'English, සිංහල සහ தமிழ் Speech',
      titleTa: 'English, சிங்களம் & தமிழ் பேச்சு',
      bodyEn:
          'Switch Board Language anytime in Settings. Offline device voices speak your cards without internet.',
      bodySi:
          'Settings වලින් ඕනෑම වෙලාවක Board Language මාරු කරන්න. Internet නැතුවත් Phone එකේ Voice එකෙන් කාඩ් කියවනවා.',
      bodyTa:
          'Settings இல் எப்போது வேண்டுமானாலும் Board Language மாற்றலாம். Internet இல்லாமலேயே Phone Voice அட்டைகளைப் பேசும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'fullscreen_mode',
      icon: Icons.fullscreen_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Full Screen Mode',
      titleSi: 'Full Screen Mode',
      titleTa: 'Full Screen Mode',
      bodyEn:
          'Turn on Full Screen in Settings to hide the top bar and give learners maximum space for cards.',
      bodySi:
          'උඩ Bar එක හංගලා කාඩ් වලට වැඩි ඉඩක් ගන්න Settings වලින් Full Screen On කරන්න.',
      bodyTa:
          'மேல் Bar ஐ மறைத்து அட்டைகளுக்கு அதிக இடம் பெற Settings இல் Full Screen ஐ On செய்யுங்கள்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'landscape_panel_toggle',
      icon: Icons.view_sidebar_rounded,
      accentColor: Color(0xFF4F46E5),
      titleEn: 'Hide or Show Landscape Sidebar',
      titleSi: 'Landscape Sidebar එක Hide / Show කරන්න',
      titleTa: 'Landscape Sidebar மறைக்க / காட்ட',
      bodyEn:
          'In Landscape, tap Hide Bar to expand the board. To bring the sidebar back, press and hold the edge arrow tab.',
      bodySi:
          'Landscape වලදී Board එක ලොකු කරන්න Hide Bar ඔබන්න. Sidebar එක ආයෙත් ගන්න අයිනේ Arrow එක ඔබාගෙන ඉන්න.',
      bodyTa:
          'Landscape இல் Board ஐ பெரிதாக்க Hide Bar தட்டவும். Sidebar ஐ மீண்டும் திறக்க ஓரத்திலுள்ள Arrow ஐ அழுத்திப் பிடிக்கவும்.',
    ),
    FeatureTip(
      id: 'grid_columns_and_alignment',
      icon: Icons.grid_view_rounded,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Grid Columns & Card Size',
      titleSi: 'Grid Columns සහ කාඩ් ප්‍රමාණය',
      titleTa: 'Grid Columns & அட்டை அளவு',
      bodyEn:
          'Adjust Grid Columns in Settings to resize cards for any hand or screen. Rows settle cleanly after scrolling.',
      bodySi:
          'ඕනෑම Screen එකකට ගැලපෙන්න කාඩ් Size එක වෙනස් කරන්න Settings වල Grid Columns හදන්න.',
      bodyTa:
          'எந்தத் திரைக்கும் ஏற்ப Card அளவை மாற்ற Settings இல் Grid Columns ஐ அமைக்கவும்.',
      actionType: FeatureTipActionType.openGridSize,
    ),
    FeatureTip(
      id: 'labels_below_for_dense_grids',
      icon: Icons.subtitles_outlined,
      accentColor: Color(0xFF0891B2),
      titleEn: 'Clear Labels on Small Cards',
      titleSi: 'පොඩි කාඩ් වලට පැහැදිලි නම්',
      titleTa: 'சிறிய Cards இல் தெளிவான பெயர்கள்',
      bodyEn:
          'Using 4+ columns? Turn off Overlay Card Labels in Settings so text sits cleanly below each picture.',
      bodySi:
          'Columns 4ක් හෝ වැඩියෙන් දාලා නම්, පින්තූරයට යටින් නම පේන්න Settings වල Overlay Card Labels Off කරන්න.',
      bodyTa:
          '4+ Columns பயன்படுத்துகிறீர்களா? படத்திற்குக் கீழே பெயர் தெரிய Settings இல் Overlay Card Labels ஐ Off செய்யுங்கள்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'custom_cards_camera_photo',
      icon: Icons.add_a_photo_rounded,
      accentColor: Color(0xFFEA580C),
      titleEn: 'Custom Cards & Smart Labels',
      titleSi: 'අලුත් කාඩ් සහ Smart Label',
      titleTa: 'புதிய Cards & Smart Label',
      bodyEn:
          'In Edit Mode, tap Add New to create cards from your camera or gallery. Smart Object Detection suggests labels from photos.',
      bodySi:
          'Edit Mode එකේ Add New ඔබලා Camera හෝ Gallery එකෙන් කාඩ් හදන්න. Smart Object Detection වලින් Photo එකට නම් යෝජනා කරනවා.',
      bodyTa:
          'Edit Mode இல் Add New தட்டி Camera அல்லது Gallery வழியாக Card உருவாக்குங்கள். Smart Object Detection படங்களுக்குப் பெயர் பரிந்துரைக்கும்.',
    ),
    FeatureTip(
      id: 'animated_gif_and_voice',
      icon: Icons.gif_box_rounded,
      accentColor: Color(0xFFDB2777),
      titleEn: 'GIFs, Short Videos & Voice',
      titleSi: 'GIF, කෙටි Video සහ Voice Record',
      titleTa: 'GIF, குறுகிய Video & குரல் பதிவு',
      bodyEn:
          'Add animated GIFs (or convert a short video up to 30s) and record your own familiar voice for any card.',
      bodySi:
          'ඕනෑම කාඩ් එකකට GIF (හෝ තත්පර 30 දක්වා Video) සහ ඔබේම හුරුපුරුදු Voice එක Record කරලා දාන්න පුළුවන්.',
      bodyTa:
          'எந்த Card க்கும் GIF (அல்லது 30s Video) மற்றும் உங்கள் சொந்தக் குரலை Record செய்து சேர்க்கலாம்.',
    ),
    FeatureTip(
      id: 'folders_and_drag_breadcrumbs',
      icon: Icons.folder_copy_rounded,
      accentColor: Color(0xFF7C3AED),
      titleEn: 'Folders & Drag Navigation',
      titleSi: 'Folders සහ Drag කරන පහසුව',
      titleTa: 'Folders & Drag வழிசெலுத்தல்',
      bodyEn:
          'Drop a card onto another in Edit Mode to group it into a folder, or tap a top breadcrumb while dragging to move between folders.',
      bodySi:
          'Edit Mode එකේ කාඩ් එකක් තව එකක් උඩට දාලා Folder හදන්න, හෝ Drag කරන ගමන් උඩ Breadcrumb ඔබලා වෙන Folder එකකට දාන්න.',
      bodyTa:
          'Edit Mode இல் ஒரு Card ஐ மற்றொன்றின் மேல் விட்டு Folder உருவாக்குங்கள், அல்லது Drag செய்யும்போது மேலுள்ள Breadcrumb ஐத் தட்டி Folder மாற்றுங்கள்.',
    ),
    FeatureTip(
      id: 'multilingual_search',
      icon: Icons.search_rounded,
      accentColor: Color(0xFF059669),
      titleEn: 'Multilingual Card Search',
      titleSi: 'භාෂා 3න්ම Card Search කරන්න',
      titleTa: '3 மொழிகளிலும் Card Search',
      bodyEn:
          'Find any card across folders using English, Sinhala, or Tamil words — even when the board uses another language.',
      bodySi:
          'Board එක වෙන භාෂාවක තිබුණත් English, සිංහල හෝ தமிழ் වචන වලින් ඕනෑම කාඩ් එකක් ඉක්මනින් හොයාගන්න.',
      bodyTa:
          'Board வேறு மொழியில் இருந்தாலும் English, சிங்களம் அல்லது தமிழ் சொற்களால் எந்த Card ஐயும் எளிதாகத் தேடலாம்.',
      actionType: FeatureTipActionType.openSearch,
    ),
    FeatureTip(
      id: 'colour_vision_and_text',
      icon: Icons.accessibility_new_rounded,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Colour Vision & Text Size',
      titleSi: 'Colour Vision සහ Text Size',
      titleTa: 'Colour Vision & எழுத்து அளவு',
      bodyEn:
          'Adjust Colour Vision Support borders, Card Text Size, Card Text Colour, and Sentence Bar styling in Settings.',
      bodySi:
          'Settings වලින් Colour Vision Support, කාඩ් අකුරු Size එක, Text Colour සහ Sentence Bar එකේ පෙනුම හදාගන්න.',
      bodyTa:
          'Settings இல் Colour Vision Support, Card எழுத்து அளவு, Text Colour மற்றும் Sentence Bar தோற்றத்தை மாற்றலாம்.',
      actionType: FeatureTipActionType.openColorVision,
    ),
    FeatureTip(
      id: 'starter_card_pack',
      icon: Icons.auto_awesome_rounded,
      accentColor: Color(0xFF6366F1),
      titleEn: 'Sri Lanka Starter Card Pack',
      titleSi: 'Sri Lanka Starter Card Pack',
      titleTa: 'Sri Lanka Starter Card Pack',
      bodyEn:
          'Load or restore the built-in multilingual Starter Card Pack anytime in Settings without losing your custom cards.',
      bodySi:
          'ඔබේ කාඩ් නැති නොවී Settings වලින් ඕනෑම වෙලාවක Starter Card Pack එක Load කරගන්න පුළුවන්.',
      bodyTa:
          'உங்கள் சொந்த Cards இழக்காமல் Settings இலிருந்து எப்போது வேண்டுமானாலும் Starter Card Pack ஐப் பெறலாம்.',
      actionType: FeatureTipActionType.openStarterPack,
    ),
    FeatureTip(
      id: 'share_cards_and_folders',
      icon: Icons.share_rounded,
      accentColor: Color(0xFF0D9488),
      titleEn: 'Share Cards & Folders',
      titleSi: 'කාඩ් සහ Folders Share කරන්න',
      titleTa: 'Cards & Folders பகிர்தல்',
      bodyEn:
          'Share cards or folders as .simpleaac.zip files via WhatsApp or Nearby Sharing. Received cards group safely into Imports.',
      bodySi:
          'කාඩ් හෝ Folders WhatsApp හෝ Nearby Sharing හරහා යවන්න. ලැබෙන කාඩ් Imports Folder එකට හෝ තෝරන තැනකට එකතු වෙනවා.',
      bodyTa:
          'Cards அல்லது Folders ஐ WhatsApp அல்லது Nearby Sharing வழியாக அனுப்புங்கள். பெறப்படும் Cards பாதுகாப்பாக Imports இல் சேரும்.',
    ),
    FeatureTip(
      id: 'local_backup_restore',
      icon: Icons.save_alt_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Offline Backup & Safe Restore',
      titleSi: 'Offline Backup සහ Restore',
      titleTa: 'Offline Backup & Restore',
      bodyEn:
          'Export a full ZIP backup of your cards, images, and voices anytime. Restore always saves a safety snapshot first.',
      bodySi:
          'ඔබේ කාඩ්, පින්තූර සහ Voice ඔක්කොම ZIP Backup එකක් විදියට Save කරන්න. Restore කරන්න කලින් Safety Copy එකක් තියාගන්නවා.',
      bodyTa:
          'உங்கள் Cards, படங்கள் மற்றும் குரல்களை ZIP Backup ஆகச் சேமிக்கலாம். Restore செய்வதற்கு முன் பாதுகாப்பு நகல் எடுக்கப்படும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'google_drive_backup',
      icon: Icons.cloud_upload_rounded,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Personal Google Drive Backup',
      titleSi: 'Google Drive Backup',
      titleTa: 'Google Drive Backup',
      bodyEn:
          'Back up to your private Google Drive app-data space when online and restore on another device with the same account.',
      bodySi:
          'Internet තියෙන වෙලාවට ඔබේ Google Drive එකේ Backup තියාගෙන, එම Account එකෙන් වෙන Phone එකක Restore කරන්න පුළුවන්.',
      bodyTa:
          'Internet உள்ளபோது உங்கள் தனிப்பட்ட Google Drive இல் Backup செய்து, அதே Account மூலம் மற்றொரு சாதனத்தில் Restore செய்யலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'caregiver_lock_and_pin_mode',
      icon: Icons.lock_outline_rounded,
      accentColor: Color(0xFFB45309),
      titleEn: 'Caregiver Lock & Pin Mode',
      titleSi: 'Caregiver Lock සහ Pin Mode',
      titleTa: 'Caregiver Lock & Pin Mode',
      bodyEn:
          'Protect Settings and editing with your phone lock, and use Pin Mode so learners stay focused on communication.',
      bodySi:
          'Settings සහ Edit Mode එක Phone Lock එකෙන් ආරක්ෂා කරන්න. ළමයාගේ අවධානය තියාගන්න Pin Mode දාන්න.',
      bodyTa:
          'Settings மற்றும் Edit Mode ஐ Phone Lock மூலம் பாதுகாக்கவும். குழந்தை கவனச்சிதறாமல் இருக்க Pin Mode பயன்படுத்தவும்.',
    ),
    FeatureTip(
      id: 'recycle_bin_recovery',
      icon: Icons.delete_sweep_rounded,
      accentColor: Color(0xFFDC2626),
      titleEn: '30-Day Recycle Bin',
      titleSi: 'දින 30 Recycle Bin',
      titleTa: '30-நாள் Recycle Bin',
      bodyEn:
          'Deleted a card or folder by mistake? Open Recycle Bin in Settings within 30 days to restore it back to its place.',
      bodySi:
          'වැරදීමකින් කාඩ් එකක් Delete වුණාද? දින 30ක් ඇතුළත Settings වල Recycle Bin එකෙන් ආයෙත් ගන්න පුළුවන්.',
      bodyTa:
          'தவறுதலாக Card Delete ஆகிவிட்டதா? 30 நாட்களுக்குள் Settings இல் உள்ள Recycle Bin மூலம் மீண்டும் Restore செய்யலாம்.',
      actionType: FeatureTipActionType.openRecycleBin,
    ),
    FeatureTip(
      id: 'visible_cards_count',
      icon: Icons.visibility_outlined,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Limit Visible Cards',
      titleSi: 'පේන කාඩ් ගණන සීමා කරන්න',
      titleTa: 'தெரியும் Cards எண்ணிக்கை',
      bodyEn:
          'Use Visible Cards Count in Settings to show just a few cards for beginners while keeping all other cards safe.',
      bodySi:
          'අනිත් කාඩ් ආරක්ෂිතව තියලා මුලින් කාඩ් කීපයක් විතරක් පෙන්වන්න Settings වල Visible Cards Count භාවිතා කරන්න.',
      bodyTa:
          'மற்ற Cards பாதுகாப்பாக இருக்க, முதலில் சில Cards மட்டும் காட்ட Settings இல் Visible Cards Count பயன்படுத்தவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'picture_only_sentence_and_cards',
      icon: Icons.image_outlined,
      accentColor: Color(0xFF0D9488),
      titleEn: 'Picture-Only Mode',
      titleSi: 'පින්තූර විතරක් පෙන්වන්න',
      titleTa: 'படம் மட்டும் பயன்முறை',
      bodyEn:
          'Use Hide Text in Sentence Bar or turn off Show Card Labels in Settings for pure picture-based communication.',
      bodySi:
          'අකුරු නැතුව පින්තූර වලින් විතරක් කතා කරන්න Settings වල Hide Text in Sentence Bar හෝ Show Card Labels Off කරන්න.',
      bodyTa:
          'எழுத்து இல்லாமல் படங்களால் மட்டும் பேச Settings இல் Hide Text in Sentence Bar அல்லது Show Card Labels ஐ Off செய்யலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'personalize_custom_colours',
      icon: Icons.palette_rounded,
      accentColor: Color(0xFF7C3AED),
      titleEn: 'Custom Theme & Colours',
      titleSi: 'Theme සහ Colours වෙනස් කරන්න',
      titleTa: 'Theme & நிறங்களை மாற்றுங்கள்',
      bodyEn:
          'Customize Dark/Light Mode, header, background, sentence bar, and card text colours (with HEX codes) in Settings.',
      bodySi:
          'Settings වලින් Dark/Light Mode, Header, Background, Sentence Bar සහ Card Text Colour කැමති විදියට හදාගන්න.',
      bodyTa:
          'Settings இல் Dark/Light Mode, Header, Background, Sentence Bar மற்றும் Card Text நிறங்களை (HEX உட்பட) மாற்றலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'haptic_feedback_and_offline_test',
      icon: Icons.vibration_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Haptics & Offline Speech Test',
      titleSi: 'Haptics සහ Offline Speech Test',
      titleTa: 'Haptics & Offline Speech Test',
      bodyEn:
          'Turn on Haptic Feedback for gentle tap vibration, and use Offline Speech Test in Settings to check device voices.',
      bodySi:
          'කාඩ් ඔබද්දී පොඩි Vibration එකක් එන්න Haptic Feedback On කරන්න. Offline Speech Test එකෙන් Voice check කරන්න.',
      bodyTa:
          'Card தட்டும்போது மென்மையான அதிர்வுக்கு Haptic Feedback On செய்யுங்கள். Offline Speech Test மூலம் குரலைச் சோதிக்கலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'categories_filter_and_create',
      icon: Icons.category_rounded,
      accentColor: Color(0xFF059669),
      titleEn: 'Filter & Add Categories',
      titleSi: 'Categories Filter සහ Add කරන්න',
      titleTa: 'Categories வடிகட்டி சேர்க்கவும்',
      bodyEn:
          'Use Choose Categories in Settings to focus on specific topics, or Add New Category for your own daily routines.',
      bodySi:
          'අවශ්‍ය විෂයන් විතරක් පෙන්වන්න Choose Categories දාන්න, නැත්නම් Add New Category වලින් අලුත් එකක් හදන්න.',
      bodyTa:
          'தேவையான தலைப்புகளை மட்டும் காட்ட Choose Categories அல்லது புதியவற்றைச் சேர்க்க Add New Category பயன்படுத்தவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'orientation_and_dpad_navigation',
      icon: Icons.screen_rotation_rounded,
      accentColor: Color(0xFF4F46E5),
      titleEn: 'Screen Orientation & Sidebar',
      titleSi: 'Screen Orientation සහ Sidebar',
      titleTa: 'Screen Orientation மற்றும் Sidebar',
      bodyEn:
          'Choose Portrait or Landscape in Settings. Use the Landscape Sidebar for easy control, and press and hold the edge arrow to show it when hidden.',
      bodySi:
          'Settings වලින් Portrait හෝ Landscape තෝරන්න. Landscape Mode එකේ Sidebar එකෙන් Board එක පහසුවෙන් පාලනය කරන්න.\nSidebar එක Hide කළාට පස්සේ ආයෙත් ගන්න Arrow එක ඔබාගෙන ඉන්න.',
      bodyTa:
          'Settings இல் Portrait அல்லது Landscape தேர்வு செய்யுங்கள். Landscape Sidebar மூலம் Board ஐ எளிதாகக் கட்டுப்படுத்தவும்; மறைந்திருந்தால் ஓர Arrow ஐ அழுத்திப் பிடிக்கவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'online_image_search_optional',
      icon: Icons.image_search_rounded,
      accentColor: Color(0xFFEA580C),
      titleEn: 'Smart Image Search',
      titleSi: 'Smart Image Search',
      titleTa: 'Smart Image Search',
      bodyEn:
          'When online, search free photos and AAC symbols right inside the Card Editor and save them locally for offline use.',
      bodySi:
          'Internet තියෙන වෙලාවට Card Editor ඇතුළෙන්ම නොමිලේ පින්තූර හොයලා Offline පාවිච්චියට Save කරගන්න.',
      bodyTa:
          'Internet உள்ளபோது Card Editor உள்ளேயே இலவசப் படங்கள் மற்றும் AAC சின்னங்களைத் தேடி Offline க்குச் சேமிக்கலாம்.',
    ),
    FeatureTip(
      id: 'nearby_sharing_offline',
      icon: Icons.wifi_tethering_rounded,
      accentColor: Color(0xFF0891B2),
      titleEn: 'Nearby Sharing Offline',
      titleSi: 'Internet නැතුව Nearby Sharing',
      titleTa: 'Internet இன்றி Nearby Sharing',
      bodyEn:
          'Send cards or full backups directly to a nearby Android device over local Wi-Fi/Bluetooth without mobile data.',
      bodySi:
          'Data නැතුවම ළඟ ඉන්න වෙන Android Phone එකකට කෙලින්ම කාඩ් හෝ Backup යවන්න පුළුවන්.',
      bodyTa:
          'Mobile Data இல்லாமலேயே அருகிலுள்ள Android சாதனத்திற்கு நேரடியாக Cards அல்லது Backup அனுப்பலாம்.',
    ),
    FeatureTip(
      id: 'import_destinations_vs_restore',
      icon: Icons.drive_folder_upload_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Import Cards vs Backup Restore',
      titleSi: 'Import Cards සහ Backup Restore',
      titleTa: 'Import Cards vs Backup Restore',
      bodyEn:
          'Import Shared Cards adds new cards to your board. Import Restore replaces the whole board after saving a safety snapshot.',
      bodySi:
          'Import Shared Cards වලින් ඔබේ Board එකට අලුත් කාඩ් එකතු වෙනවා. Import Restore වලින් මුළු Board එකම Restore වෙනවා.',
      bodyTa:
          'Import Shared Cards உங்கள் Board இல் புதிய Cards சேர்க்கும். Import Restore பாதுகாப்பு நகலுக்குப் பின் முழு Board ஐயும் மீட்டெடுக்கும்.',
    ),
    FeatureTip(
      id: 'pin_mode_back_lock_and_drawer_expand',
      icon: Icons.shield_outlined,
      accentColor: Color(0xFFB45309),
      titleEn: 'Child Focus & Full-Screen Settings',
      titleSi: 'Pin Mode Back Lock සහ Full-Screen Settings',
      titleTa: 'Pin Mode Back Lock & Full-Screen Settings',
      bodyEn:
          'Turn on Disable Back Card in Pin Mode for focused practice, and swipe left on Settings to expand it full screen.',
      bodySi:
          'අවධානය තියාගන්න Disable Back Card in Pin Mode දාන්න. Settings වමට Swipe කරලා Full Screen කරගන්න පුළුවන්.',
      bodyTa:
          'கவனத்தைத் தக்கவைக்க Disable Back Card in Pin Mode இயக்கவும். Settings ஐ இடதுபுறம் Swipe செய்து முழுத்திரையில் பார்க்கலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'keep_screen_on',
      icon: Icons.wb_sunny_rounded,
      accentColor: Color(0xFFD97706),
      titleEn: 'Keep Screen On',
      titleSi: 'Keep Screen On',
      titleTa: 'Keep Screen On',
      bodyEn:
          'Enable Keep Screen On in Settings or the Landscape Sidebar to stop the screen from timing out while communicating.',
      bodySi:
          'කතා කරද්දී Screen එක Off නොවී තියාගන්න Settings හෝ Landscape Sidebar එකෙන් Keep Screen On දාන්න.',
      bodyTa:
          'பேசும்போது திரை அணைவதைத் தடுக்க Settings அல்லது Landscape Sidebar இல் Keep Screen On ஐ இயக்கவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
  ];

  Future<void> loadPreferences() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _showStartupTips = prefs.getBool(prefShowStartupTips) ?? true;
    _lastTipIndex = prefs.getInt(prefLastTipIndex) ?? -1;
    _loaded = true;
  }

  Future<void> setShowStartupTips(bool value) async {
    _showStartupTips = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefShowStartupTips, value);
  }

  /// Marks this session as having handled startup tips so rotation/navigation
  /// or activity recreation never replays a startup tip in the same session.
  void suppressForSession() {
    _sessionConsumed = true;
  }

  /// Returns the next rotated tip index for automatic startup display, or null
  /// if startup tips are disabled or already shown/suppressed this session.
  Future<int?> consumeNextStartupTipIndex() async {
    await loadPreferences();
    if (!_showStartupTips || _sessionConsumed || catalogue.isEmpty) {
      return null;
    }
    _sessionConsumed = true;
    final nextIndex = (_lastTipIndex + 1) % catalogue.length;
    _lastTipIndex = nextIndex;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(prefLastTipIndex, nextIndex);
    return nextIndex;
  }

  @visibleForTesting
  static void resetForTesting({
    bool showStartupTips = true,
    int lastTipIndex = -1,
    bool sessionConsumed = false,
  }) {
    instance._showStartupTips = showStartupTips;
    instance._lastTipIndex = lastTipIndex;
    instance._sessionConsumed = sessionConsumed;
    instance._dragNavigationHintShownThisSession = false;
    instance._loaded = false;
  }
}
