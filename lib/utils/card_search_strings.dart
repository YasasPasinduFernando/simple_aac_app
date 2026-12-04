/// Trilingual (EN/SI/TA) strings for Search Cards.
class CardSearchStrings {
  final String language;

  const CardSearchStrings(this.language);

  String _pick(String en, String si, String ta) {
    if (language == 'si') return si;
    if (language == 'ta') return ta;
    return en;
  }

  String get title => _pick(
        'Search Cards',
        'කාඩ්පත් සොයන්න',
        'அட்டைகளைத் தேடு',
      );
  String get settingsSubtitle => _pick(
        'Find cards in English, Sinhala or Tamil',
        'ඉංග්‍රීසි, සිංහල හෝ දෙමළෙන් කාඩ්පත් සොයන්න',
        'ஆங்கிலம், சிங்களம் அல்லது தமிழில் அட்டைகளைத் தேடுங்கள்',
      );
  String get hintText => _pick(
        'Search in English, Sinhala or Tamil...',
        'ඉංග්‍රීසි, සිංහල හෝ දෙමළෙන් ටයිප් කරන්න...',
        'ஆங்கிலம், சிங்களம் அல்லது தமிழில் தட்டச்சு செய்க...',
      );
  String get clearLabel => _pick('Clear search', 'සෙවුම හිස් කරන්න', 'தேடலை அழி');
  String get noResultsTitle => _pick(
        'No matching cards',
        'ගැළපෙන කාඩ්පත් නොමැත',
        'பொருந்தும் அட்டைகள் இல்லை',
      );
  String get noResultsBody => _pick(
        'Try another word in English, Sinhala or Tamil.',
        'ඉංග්‍රීසි, සිංහල හෝ දෙමළෙන් වෙනත් වචනයක් උත්සාහ කරන්න.',
        'ஆங்கிலம், சிங்களம் அல்லது தமிழில் வேறு சொல்லை முயற்சிக்கவும்.',
      );

  String resultsCount(int count) {
    if (count == 1) {
      return _pick('1 card found', 'කාඩ්පත් 1 ක් හමුවිය', '1 அட்டை கிடைத்தது');
    }
    return _pick(
      '$count cards found',
      'කාඩ්පත් $count ක් හමුවිය',
      '$count அட்டைகள் கிடைத்தன',
    );
  }

  String boardLanguageBadge(String boardLanguage) {
    final langName = switch (boardLanguage) {
      'si' => 'සිංහල',
      'ta' => 'தமிழ்',
      _ => 'English',
    };
    return _pick('Board: $langName', 'පුවරුව: $langName', 'பலகை: $langName');
  }
}
