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
      titleSi: 'වාක්‍ය සාදා කතා කරන්න',
      titleTa: 'வாக்கியங்களை உருவாக்கிப் பேசுங்கள்',
      bodyEn:
          'Tap cards to add words to the sentence bar, then tap Speak. Use Delete for the last word or Clear to start fresh.',
      bodySi:
          'වාක්‍ය තීරුවට වචන එක් කිරීමට කාඩ්පත් තට්ටු කර, Speak ඔබන්න. අවසන් වචනය මකා දැමීමට Delete හෝ සියල්ල ඉවත් කිරීමට Clear භාවිතා කරන්න.',
      bodyTa:
          'வாக்கியப் பட்டையில் சொற்களைச் சேர்க்க அட்டைகளைத் தட்டி, Speak அழுத்தவும். கடைசி சொல்லை நீக்க Delete அல்லது அனைத்தையும் அழிக்க Clear பயன்படுத்தவும்.',
    ),
    FeatureTip(
      id: 'offline_multilingual_speech',
      icon: Icons.translate_rounded,
      accentColor: Color(0xFF0D9488),
      titleEn: 'English, Sinhala & Tamil Speech',
      titleSi: 'ඉංග්‍රීසි, සිංහල සහ දෙමළ කථනය',
      titleTa: 'ஆங்கிலம், சிங்களம் மற்றும் தமிழ் பேச்சு',
      bodyEn:
          'Switch board language anytime in Settings. Offline device voices speak your cards without needing an internet connection.',
      bodySi:
          'Settings හරහා ඕනෑම වේලාවක භාෂාව මාරු කරන්න. අන්තර්ජාලය නොමැතිවම උපාංගයේ හඬ මගින් කාඩ්පත් කියවයි.',
      bodyTa:
          'Settings இல் எப்போது வேண்டுமானாலும் மொழியை மாற்றலாம். இணையம் இல்லாமலேயே சாதனக் குரல்கள் அட்டைகளைப் பேசும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'fullscreen_mode',
      icon: Icons.fullscreen_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Distraction-Free Full Screen',
      titleSi: 'බාධා රහිත පූර්ණ තිර ප්‍රකාරය',
      titleTa: 'கவனச்சிதறல் இல்லா முழுத்திரை',
      bodyEn:
          'Enable Full Screen Mode in Settings to give learners maximum communication space by hiding the top app bar.',
      bodySi:
          'ඉහළ තීරුව සඟවා සන්නිවේදනය සඳහා වැඩි ඉඩක් ලබා ගැනීමට Settings හි Full Screen Mode සක්‍රිය කරන්න.',
      bodyTa:
          'மேல் பட்டையை மறைத்துப் பேசுவதற்கு அதிக இடம் பெற Settings இல் Full Screen Mode ஐ இயக்கவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'landscape_panel_toggle',
      icon: Icons.view_sidebar_rounded,
      accentColor: Color(0xFF4F46E5),
      titleEn: 'Hide or Reveal Landscape Panel',
      titleSi: 'තිරස් පැති පැනලය සඟවන්න හෝ පෙන්වන්න',
      titleTa: 'பக்கவாட்டுப் பலகையை மறைக்கவும் அல்லது காட்டவும்',
      bodyEn:
          'In landscape orientation, tap Hide Bar on the right navigation panel to expand the card grid, and tap the edge tab to bring it back.',
      bodySi:
          'තිරස් දිශානතියේදී කාඩ්පත් ඉඩ වැඩි කිරීමට දකුණු පැනලයේ Hide Bar තට්ටු කරන්න; නැවත ගෙන්වීමට දාරයේ ඇති බොත්තම තට්ටු කරන්න.',
      bodyTa:
          'கிடைமட்ட நிலையில் அட்டைகளுக்கு அதிக இடம் பெற வலது பலகையில் Hide Bar ஐத் தட்டவும்; மீண்டும் திறக்க ஓரத் தாவலைத் தட்டவும்.',
    ),
    FeatureTip(
      id: 'grid_columns_and_alignment',
      icon: Icons.grid_view_rounded,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Grid Columns & Smooth Alignment',
      titleSi: 'ජාලක තීරු සහ පේළි පෙළගැස්ම',
      titleTa: 'கட்ட நிரல்கள் மற்றும் மென்மையான சீரமைப்பு',
      bodyEn:
          'Adjust Grid Columns in Settings to resize cards for any hand or screen. After scrolling stops, rows gently settle into clean view.',
      bodySi:
          'ඕනෑම තිරයකට ගැලපෙන ලෙස කාඩ්පත් ප්‍රමාණය වෙනස් කිරීමට Settings හි Grid Columns සකසන්න. අනුචලනය නතර වූ පසු පේළි පැහැදිලිව පෙළගැසේ.',
      bodyTa:
          'எந்தத் திரைக்கும் ஏற்ப அட்டை அளவை மாற்ற Settings இல் Grid Columns அமைக்கவும். உருட்டுதல் நின்றவுடன் வரிசைகள் தெளிவாகச் சீரமையும்.',
      actionType: FeatureTipActionType.openGridSize,
    ),
    FeatureTip(
      id: 'labels_below_for_dense_grids',
      icon: Icons.subtitles_outlined,
      accentColor: Color(0xFF0891B2),
      titleEn: 'Clear Labels on Dense Grids',
      titleSi: 'කුඩා කාඩ්පත් සඳහා පැහැදිලි නාම',
      titleTa: 'சிறிய அட்டைகளுக்கான தெளிவான பெயர்கள்',
      bodyEn:
          'Using 4 or more columns? Turn off Overlay Card Labels on Images in Settings to place text cleanly below each picture.',
      bodySi:
          'තීරු 4ක් හෝ වැඩි ගණනක් භාවිතා කරන්නේ නම්, රූපයට පහළින් අකුරු පෙන්වීමට Overlay Card Labels on Images අක්‍රිය කරන්න.',
      bodyTa:
          '4 அல்லது அதற்கு மேற்பட்ட நிரல்களைப் பயன்படுத்துகிறீர்களா? படத்திற்குக் கீழே பெயர்களைக் காட்ட Overlay Card Labels on Images ஐ அணைக்கவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'custom_cards_camera_photo',
      icon: Icons.add_a_photo_rounded,
      accentColor: Color(0xFFEA580C),
      titleEn: 'Custom Cards & Smart Object Detection',
      titleSi: 'අභිරුචි කාඩ්පත් සහ ස්මාර්ට් හඳුනාගැනීම',
      titleTa: 'தனிப்பயன் அட்டைகள் & ஸ்மார்ட் பொருள் கண்டறிதல்',
      bodyEn:
          'In Edit Mode, tap Add New to create cards from your camera or gallery. Smart Object Detection can suggest card labels from photos.',
      bodySi:
          'Edit Mode හි Add New තට්ටු කර කැමරාවෙන් හෝ ගැලරියෙන් කාඩ්පත් සාදන්න. Smart Object Detection මගින් ඡායාරූපවලට නාම යෝජනා කරයි.',
      bodyTa:
          'Edit Mode இல் Add New தட்டி கேமரா அல்லது கேலரியிலிருந்து அட்டைகளை உருவாக்குங்கள். Smart Object Detection படங்களுக்குப் பெயர்களைப் பரிந்துரைக்கும்.',
    ),
    FeatureTip(
      id: 'animated_gif_and_voice',
      icon: Icons.gif_box_rounded,
      accentColor: Color(0xFFDB2777),
      titleEn: 'Animated GIFs & Caregiver Voice',
      titleSi: 'සජීවිකරණ GIF සහ රැකවරණ හඬ පටිගත කිරීම්',
      titleTa: 'அனிமேஷன் GIF & பராமரிப்பாளர் குரல் பதிவுகள்',
      bodyEn:
          'Add animated GIFs (or convert a short video clip up to 30s) and record your own familiar voice for any communication card.',
      bodySi:
          'ඕනෑම කාඩ්පතකට සජීවිකරණ GIF (හෝ තත්පර 30 දක්වා කෙටි වීඩියෝ) සහ ඔබේම හුරුපුරුදු හඬ පටිගත කිරීමක් එක් කළ හැක.',
      bodyTa:
          'எந்த அட்டைக்கும் அனிமேஷன் GIF (அல்லது 30 வினாடி குறுகிய வீடியோ) மற்றும் உங்கள் சொந்தக் குரல் பதிவைச் சேர்க்கலாம்.',
    ),
    FeatureTip(
      id: 'folders_and_drag_breadcrumbs',
      icon: Icons.folder_copy_rounded,
      accentColor: Color(0xFF7C3AED),
      titleEn: 'Folders, Nesting & Drag Navigation',
      titleSi: 'ෆෝල්ඩර සහ ඇදගෙන යාමේ මගපෙන්වීම',
      titleTa: 'கோப்புறைகள் மற்றும் இழுத்துச் செல்லும் வழிசெலுத்தல்',
      bodyEn:
          'Organize words into nested folders. In Edit Mode, drop a card onto another to group it, or tap a folder breadcrumb while dragging to move across folders.',
      bodySi:
          'වචන ෆෝල්ඩර තුළ සංවිධානය කරන්න. Edit Mode හිදී කාඩ්පතක් තවත් එකක් මත තබා ෆෝල්ඩර සාදන්න, හෝ ඇදගෙන යන අතරතුර ඉහළ breadcrumb තට්ටු කරන්න.',
      bodyTa:
          'சொற்களைக் கோப்புறைகளில் ஒழுங்கமைக்கவும். Edit Mode இல் அட்டையை மற்றொன்றின் மேல் விட்டு கோப்புறையாக்கவும், அல்லது இழுக்கும்போது மேலே உள்ள கோப்புறைப் பாதையைத் தட்டவும்.',
    ),
    FeatureTip(
      id: 'multilingual_search',
      icon: Icons.search_rounded,
      accentColor: Color(0xFF059669),
      titleEn: 'Multilingual Card Search',
      titleSi: 'බහුභාෂා කාඩ්පත් සෙවුම',
      titleTa: 'பன்மொழி அட்டைத் தேடல்',
      bodyEn:
          'Find any card across folders using English, Sinhala, or Tamil words — even if your board is currently set to another language.',
      bodySi:
          'පුවරුව වෙනත් භාෂාවක තිබුණද ඉංග්‍රීසි, සිංහල හෝ දෙමළ වචනවලින් ඕනෑම කාඩ්පතක් පහසුවෙන් සොයා ගන්න.',
      bodyTa:
          'பலகை வேறு மொழியில் இருந்தாலும் ஆங்கிலம், சிங்களம் அல்லது தமிழ் சொற்களால் எந்த அட்டையையும் தேடலாம்.',
      actionType: FeatureTipActionType.openSearch,
    ),
    FeatureTip(
      id: 'colour_vision_and_text',
      icon: Icons.accessibility_new_rounded,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Colour Vision & Text Customization',
      titleSi: 'වර්ණ දෘෂ්ටි සහය සහ අකුරු සැකසුම්',
      titleTa: 'நிறப் பார்வை ஆதரவு & எழுத்து அமைப்புகள்',
      bodyEn:
          'Customize Colour Vision Support borders/contrast, Card Text Size, Custom Card Text Colour, and Sentence Bar appearance in Settings.',
      bodySi:
          'Settings හරහා Colour Vision Support, කාඩ්පත් අකුරු ප්‍රමාණය, වර්ණය සහ වාක්‍ය තීරුවේ පෙනුම සකසා ගත හැක.',
      bodyTa:
          'Settings இல் Colour Vision Support, அட்டை எழுத்து அளவு, நிறம் மற்றும் வாக்கியப் பட்டையின் தோற்றத்தை மாற்றலாம்.',
      actionType: FeatureTipActionType.openColorVision,
    ),
    FeatureTip(
      id: 'starter_card_pack',
      icon: Icons.auto_awesome_rounded,
      accentColor: Color(0xFF6366F1),
      titleEn: 'Sri Lanka Starter Card Pack',
      titleSi: 'ශ්‍රී ලංකා ආරම්භක කාඩ්පත් එකතුව',
      titleTa: 'இலங்கை தொடக்க அட்டைத் தொகுப்பு',
      bodyEn:
          'Load or restore the built-in multilingual Starter Card Pack anytime from Settings without losing your custom cards.',
      bodySi:
          'ඔබේ කාඩ්පත්වලට හානි නොවී Settings හරහා ඕනෑම වේලාවක ආරම්භක කාඩ්පත් එකතුව ලබා ගත හැක.',
      bodyTa:
          'உங்கள் சொந்த அட்டைகளை இழக்காமல் Settings இலிருந்து எப்போது வேண்டுமானாலும் தொடக்க அட்டைத் தொகுப்பைப் பெறலாம்.',
      actionType: FeatureTipActionType.openStarterPack,
    ),
    FeatureTip(
      id: 'share_cards_and_folders',
      icon: Icons.share_rounded,
      accentColor: Color(0xFF0D9488),
      titleEn: 'Share Cards, Folders & Imports Folder',
      titleSi: 'කාඩ්පත් සහ ෆෝල්ඩර බෙදාගැනීම',
      titleTa: 'அட்டைகள் & கோப்புறைகளைப் பகிர்தல்',
      bodyEn:
          'Share individual cards or complete folders as .simpleaac.zip packages via WhatsApp or Nearby Sharing. Received cards safely group into your Imports folder or a chosen folder.',
      bodySi:
          'තනි කාඩ්පත් හෝ සම්පූර්ණ ෆෝල්ඩර WhatsApp හෝ Nearby Sharing මගින් බෙදාගන්න. ලැබෙන කාඩ්පත් Imports ෆෝල්ඩරයට හෝ ඔබ තෝරන ස්ථානයට එක් කළ හැක.',
      bodyTa:
          'தனி அட்டைகள் அல்லது முழு கோப்புறைகளையும் WhatsApp அல்லது Nearby Sharing வழியாகப் பகிருங்கள். பெறப்படும் அட்டைகள் Imports கோப்புறையில் சேரும்.',
    ),
    FeatureTip(
      id: 'local_backup_restore',
      icon: Icons.save_alt_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Offline Backup & Safe Restore',
      titleSi: 'නොබැඳි උපස්ථය සහ ආරක්ෂිත ප්‍රතිසාධනය',
      titleTa: 'ஆஃப்லைன் காப்புப்பிரதி & பாதுகாப்பான மீட்டமைப்பு',
      bodyEn:
          'Export a full ZIP backup of your cards, images, and recordings anytime. Restoration validates the archive and keeps a safety snapshot first.',
      bodySi:
          'ඔබේ කාඩ්පත්, රූප සහ හඬ පටිගත කිරීම් ZIP උපස්ථයක් ලෙස සුරකින්න. ප්‍රතිසාධනයට පෙර ආරක්ෂිත පිටපතක් ස්වයංක්‍රීයව තබා ගනී.',
      bodyTa:
          'அட்டைகள், படங்கள் மற்றும் குரல் பதிவுகளை ZIP காப்புப்பிரதியாகச் சேமிக்கலாம். மீட்டமைக்கும் முன் பாதுகாப்பு நகல் தானாகவே எடுக்கப்படும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'google_drive_backup',
      icon: Icons.cloud_upload_rounded,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Personal Google Drive Backup',
      titleSi: 'පුද්ගලික Google Drive උපස්ථය',
      titleTa: 'தனிப்பட்ட Google Drive காப்புப்பிரதி',
      bodyEn:
          'Back up to your private Google Drive app-data space when online, switch Google accounts anytime, and restore on another compatible device signed into that account.',
      bodySi:
          'අන්තර්ජාලය ඇති විට ඔබේ පුද්ගලික Google Drive යෙදුම්-දත්ත අවකාශයේ උපස්ථ සුරකින්න. එම ගිණුමෙන් වෙනත් උපාංගයක ප්‍රතිසාධනය කළ හැක.',
      bodyTa:
          'இணையம் உள்ளபோது உங்கள் தனிப்பட்ட Google Drive ஆப்-தரவு பகுதியில் சேமித்து, அதே கணக்கின் மூலம் மற்றொரு சாதனத்தில் மீட்டெடுக்கலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'caregiver_lock_and_pin_mode',
      icon: Icons.lock_outline_rounded,
      accentColor: Color(0xFFB45309),
      titleEn: 'Caregiver Lock & Pinned Child Mode',
      titleSi: 'රැකවරණ අගුල සහ ළමා පින් ප්‍රකාරය',
      titleTa: 'பராமரிப்பாளர் பூட்டு & குழந்தை பின் பயன்முறை',
      bodyEn:
          'Protect Settings and editing with your phone lock/PIN, and use Pin mode on a folder or board so learners stay focused on communication.',
      bodySi:
          'Settings සහ සංස්කරණ කටයුතු දුරකථන අගුලෙන් ආරක්ෂා කරන්න. සන්නිවේදනයට අවධානය යොමු කිරීමට Pin ප්‍රකාරය භාවිතා කරන්න.',
      bodyTa:
          'அமைப்புகள் மற்றும் திருத்தங்களைத் தொலைபேசி பூட்டு மூலம் பாதுகாக்கவும். கவனத்தைச் சிதறாமல் இருக்க Pin பயன்முறையைப் பயன்படுத்தவும்.',
    ),
    FeatureTip(
      id: 'recycle_bin_recovery',
      icon: Icons.delete_sweep_rounded,
      accentColor: Color(0xFFDC2626),
      titleEn: '30-Day Recycle Bin Recovery',
      titleSi: 'දින 30 ප්‍රතිචක්‍රීකරණ බඳුන',
      titleTa: '30-நாள் மறுசுழற்சித் தொட்டி மீட்பு',
      bodyEn:
          'Accidentally deleted a card or folder? Open Recycle Bin in Settings within 30 days to restore it back to its place.',
      bodySi:
          'අත්වැරදීමකින් කාඩ්පතක් මැකුණාද? දින 30ක් ඇතුළත Settings හි Recycle Bin වෙතින් එය නැවත ප්‍රතිසාධනය කරන්න.',
      bodyTa:
          'தவறுதலாக அட்டையை நீக்கிவிட்டீர்களா? 30 நாட்களுக்குள் Settings இல் உள்ள Recycle Bin மூலம் அதை மீண்டும் மீட்டெடுக்கலாம்.',
      actionType: FeatureTipActionType.openRecycleBin,
    ),
    FeatureTip(
      id: 'visible_cards_count',
      icon: Icons.visibility_outlined,
      accentColor: Color(0xFF0284C7),
      titleEn: 'Limit Visible Cards for Beginners',
      titleSi: 'ආරම්භකයින් සඳහා පෙනෙන කාඩ්පත් සීමා කරන්න',
      titleTa: 'தொடக்கநிலையாளர்களுக்குக் காட்டும் அட்டைகளைக் குறைக்கவும்',
      bodyEn:
          'Use Visible Cards Count in Settings to show only a few cards at first, reducing visual clutter while keeping all other cards safely stored.',
      bodySi:
          'අනෙකුත් කාඩ්පත් සුරක්ෂිතව තබා ගනිමින් මුලින් කාඩ්පත් කිහිපයක් පමණක් පෙන්වීමට Settings හි Visible Cards Count භාවිතා කරන්න.',
      bodyTa:
          'மற்ற அட்டைகளைப் பாதுகாப்பாக வைத்துக்கொண்டே முதலில் சில அட்டைகளை மட்டும் காட்ட Settings இல் Visible Cards Count பயன்படுத்தவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'picture_only_sentence_and_cards',
      icon: Icons.image_outlined,
      accentColor: Color(0xFF0D9488),
      titleEn: 'Picture-Only Cards & Sentence Bar',
      titleSi: 'රූප පමණක් ඇති කාඩ්පත් සහ වාක්‍ය තීරුව',
      titleTa: 'படம் மட்டும் அட்டைகள் & வாக்கியப் பட்டை',
      bodyEn:
          'Turn on Hide Text in Sentence Bar or turn off Show Card Labels in Settings for pure picture-based communication without reading pressure.',
      bodySi:
          'අකුරු කියවීමකින් තොරව රූප මගින් පමණක් සන්නිවේදනය කිරීමට Settings හි Hide Text in Sentence Bar හෝ Show Card Labels සකසන්න.',
      bodyTa:
          'எழுத்து வாசிப்பின்றி படங்களால் மட்டும் பேச Settings இல் Hide Text in Sentence Bar அல்லது Show Card Labels ஐ மாற்றலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'personalize_custom_colours',
      icon: Icons.palette_rounded,
      accentColor: Color(0xFF7C3AED),
      titleEn: 'Give Your Board a Personal Look',
      titleSi: 'ඔබේ පුවරුවට පෞද්ගලික පෙනුමක් දෙන්න',
      titleTa: 'உங்கள் பலகைக்கு விருப்பமான தோற்றம் அளியுங்கள்',
      bodyEn:
          'Customize Dark/Light Mode, header, board background, sentence bar, and card label colours (including HEX codes) from Settings.',
      bodySi:
          'Settings වෙතින් Dark/Light Mode, ශීර්ෂය, පසුබිම, වාක්‍ය තීරුව සහ කාඩ්පත් වර්ණ (HEX අගයන් ඇතුළුව) අභිරුචිකරණය කරන්න.',
      bodyTa:
          'Settings இல் Dark/Light Mode, தலைப்பு, பின்னணி, வாக்கியப் பட்டை மற்றும் அட்டை நிறங்களை (HEX குறியீடுகள் உட்பட) மாற்றலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'haptic_feedback_and_offline_test',
      icon: Icons.vibration_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Tactile Haptics & Offline Speech Test',
      titleSi: 'ස්පර්ශ ප්‍රතිචාරය සහ හඬ පරීක්ෂාව',
      titleTa: 'அதிர்வு உணர்வு & ஆஃப்லைன் பேச்சுச் சோதனை',
      bodyEn:
          'Enable Haptic Feedback in Settings for a gentle vibration when tapping cards, and use Offline Speech Test to verify your device voices.',
      bodySi:
          'කාඩ්පත් තට්ටු කිරීමේදී මෘදු කම්පනයක් සඳහා Haptic Feedback සක්‍රිය කර, Offline Speech Test මගින් හඬ පරීක්ෂා කරන්න.',
      bodyTa:
          'அட்டைகளைத் தட்டும்போது மென்மையான அதிர்வுக்கு Haptic Feedback ஐ இயக்கவும்; Offline Speech Test மூலம் குரல்களைச் சோதிக்கலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'categories_filter_and_create',
      icon: Icons.category_rounded,
      accentColor: Color(0xFF059669),
      titleEn: 'Filter & Organize with Categories',
      titleSi: 'ප්‍රවර්ග මගින් පෙරා සංවිධානය කරන්න',
      titleTa: 'வகைகளால் வடிகட்டி ஒழுங்கமைக்கவும்',
      bodyEn:
          'Use Choose Categories in Settings to focus on one or more topics (like Food or Feelings), or Add New Category for custom routines.',
      bodySi:
          'විෂයන් එකක් හෝ කිහිපයක් පෙන්වීමට Choose Categories භාවිතා කරන්න, නැතහොත් Add New Category මගින් නව ප්‍රවර්ග එක් කරන්න.',
      bodyTa:
          'குறிப்பிட்ட தலைப்புகளைக் காட்ட Choose Categories பயன்படுத்தவும், அல்லது Add New Category மூலம் புதிய வகைகளை உருவாக்கவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'orientation_and_dpad_navigation',
      icon: Icons.screen_rotation_rounded,
      accentColor: Color(0xFF4F46E5),
      titleEn: 'Orientation Lock & Landscape Controls',
      titleSi: 'දිශානති අගුල සහ තිරස් පාලන',
      titleTa: 'திரை சுழற்சி பூட்டு & கிடைமட்ட பொத்தான்கள்',
      bodyEn:
          'Lock Portrait or Landscape in Settings, and use the side Home, Back, and Up/Down/Left/Right buttons in landscape for steady navigation.',
      bodySi:
          'Settings හි Portrait හෝ Landscape අගුළු දමන්න; තිරස් ආකාරයේදී පැති Home, Back සහ දිශා බොත්තම් භාවිතා කරන්න.',
      bodyTa:
          'Settings இல் Portrait அல்லது Landscape ஐப் பூட்டவும்; கிடைமட்ட நிலையில் பக்கவாட்டு Home, Back மற்றும் திசைப் பொத்தான்களைப் பயன்படுத்தவும்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'online_image_search_optional',
      icon: Icons.image_search_rounded,
      accentColor: Color(0xFFEA580C),
      titleEn: 'Search Online Pictures When Creating Cards',
      titleSi: 'කාඩ්පත් සෑදීමේදී අන්තර්ජාල රූප සොයන්න',
      titleTa: 'அட்டை உருவாக்கும்போது ஆன்லைன் படங்களைத் தேடுங்கள்',
      bodyEn:
          'When online, use the card editor picture search to find clear photos and symbols for new words, then save them locally for offline use.',
      bodySi:
          'අන්තර්ජාලය ඇති විට නව වචන සඳහා රූප සොයා ගෙන, පසුව අන්තර්ජාලය නොමැතිව භාවිතා කිරීමට උපාංගයේ සුරකින්න.',
      bodyTa:
          'இணையம் உள்ளபோது புதிய சொற்களுக்குப் படங்களைத் தேடி, பின்னர் ஆஃப்லைனில் பயன்படுத்தச் சாதனத்தில் சேமிக்கலாம்.',
    ),
    FeatureTip(
      id: 'nearby_sharing_offline',
      icon: Icons.wifi_tethering_rounded,
      accentColor: Color(0xFF0891B2),
      titleEn: 'Nearby Sharing Without Internet',
      titleSi: 'අන්තර්ජාලය නොමැතිව Nearby බෙදාගැනීම',
      titleTa: 'இணையம் இன்றி Nearby பகிர்வு',
      bodyEn:
          'Send cards or full backups directly to another nearby Android device over local Wi-Fi/Bluetooth without mobile data.',
      bodySi:
          'ජංගම දත්ත නොමැතිව අසල ඇති වෙනත් Android උපාංගයකට සෘජුවම කාඩ්පත් හෝ සම්පූර්ණ උපස්ථ යවන්න.',
      bodyTa:
          'மொபைல் டேட்டா இல்லாமல் அருகிலுள்ள மற்றொரு Android சாதனத்திற்கு அட்டைகள் அல்லது முழு காப்புப்பிரதியை அனுப்பலாம்.',
    ),
    FeatureTip(
      id: 'import_destinations_vs_restore',
      icon: Icons.drive_folder_upload_rounded,
      accentColor: Color(0xFF2563EB),
      titleEn: 'Import Cards vs Full Backup Restore',
      titleSi: 'කාඩ්පත් ආනයනය සහ සම්පූර්ණ ප්‍රතිසාධනය',
      titleTa: 'அட்டை இறக்குமதி vs முழு காப்புப்பிரதி மீட்டமைப்பு',
      bodyEn:
          'Import Shared Cards safely adds packages into your Imports folder or a chosen folder. Import Restore replaces the whole board after saving a snapshot.',
      bodySi:
          'Import Shared Cards ඔබේ පවතින කාඩ්පත්වලට පැකේජ එක් කරයි. Import Restore මගින් ආරක්ෂිත පිටපතක් තබා මුළු පුවරුවම ප්‍රතිසාධනය කරයි.',
      bodyTa:
          'Import Shared Cards ஏற்கனவே உள்ள பலகையில் புதிய அட்டைகளைச் சேர்க்கும். Import Restore பாதுகாப்பு நகலுக்குப் பின் முழு பலகையையும் மீட்டெடுக்கும்.',
    ),
    FeatureTip(
      id: 'pin_mode_back_lock_and_drawer_expand',
      icon: Icons.shield_outlined,
      accentColor: Color(0xFFB45309),
      titleEn: 'Extra Child Focus & Full-Screen Settings',
      titleSi: 'ළමා අවධානය සහ පූර්ණ තිර සැකසුම්',
      titleTa: 'குழந்தை கவனம் & முழுத்திரை அமைப்புகள்',
      bodyEn:
          'Enable Disable Back Card in Pin Mode for focused practice, and swipe left on Settings (or toggle Open Settings Full Screen) for easier caregiver editing.',
      bodySi:
          'අවධානය සඳහා Disable Back Card in Pin Mode සක්‍රිය කරන්න; Settings වමට ස්වයිප් කර පූර්ණ තිරයෙන් පහසුවෙන් සකසන්න.',
      bodyTa:
          'கவனத்தைத் தக்கவைக்க Disable Back Card in Pin Mode இயக்கவும்; Settings ஐ இடதுபுறம் இழுத்து முழுத்திரையில் எளிதாக மாற்றலாம்.',
      actionType: FeatureTipActionType.openSettings,
    ),
    FeatureTip(
      id: 'keep_screen_on',
      icon: Icons.wb_sunny_rounded,
      accentColor: Color(0xFFD97706),
      titleEn: 'Keep Your Communication Board Ready',
      titleSi: 'සන්නිවේදන පුවරුව සූදානම්ව තබන්න',
      titleTa: 'உங்கள் தகவல் பலகையைத் தயாராக வைத்திருங்கள்',
      bodyEn:
          'Enable Keep Screen On in Settings or the landscape panel to prevent the display from timing out while using Simple AAC. This optional setting may increase battery use.',
      bodySi:
          'Simple AAC භාවිතයේදී තිරය නිවී යාම වැළැක්වීමට Settings හෝ තිරස් පැනලයේ Keep Screen On සක්‍රිය කරන්න. මෙය විකල්ප වන අතර බැටරි භාවිතය වැඩි විය හැක.',
      bodyTa:
          'Simple AAC பயன்படுத்தும்போது திரை அணைவதைத் தடுக்க Settings அல்லது கிடைமட்டப் பலகையில் Keep Screen On ஐ இயக்கவும். இது பேட்டரி பயன்பாட்டை அதிகரிக்கலாம்.',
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
