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
        'Cards සොයන්න',
        'Cards தேடுங்கள்',
      );
  String get settingsSubtitle => _pick(
        'Find cards in English, Sinhala or Tamil',
        'English, සිංහල හෝ தமிழ் වලින් Cards සොයන්න',
        'English, சிங்களம் அல்லது தமிழில் Cards தேடுங்கள்',
      );
  String get hintText => _pick(
        'Search in English, Sinhala or Tamil...',
        'English, සිංහල හෝ தமிழ் වලින් Type කරන්න...',
        'English, சிங்களம் அல்லது தமிழில் Type செய்யவும்...',
      );
  String get clearLabel => _pick('Clear search', 'හිස් කරන්න', 'அழி');
  String get noResultsTitle => _pick(
        'No matching cards',
        'ගැළපෙන Cards නැහැ',
        'பொருந்தும் Cards இல்லை',
      );
  String get noResultsBody => _pick(
        'Try another word in English, Sinhala or Tamil.',
        'English, සිංහල හෝ தமிழ் වලින් වෙනත් වචනයක් උත්සාහ කරන්න.',
        'English, சிங்களம் அல்லது தமிழில் வேறு வார்த்தையை முயற்சிக்கவும்.',
      );

  String resultsCount(int count) {
    if (count == 1) {
      return _pick('1 card found', 'Card 1 ක් හමුවිය', '1 Card கிடைத்தது');
    }
    return _pick(
      '$count cards found',
      'Cards $count ක් හමුවිය',
      '$count Cards கிடைத்தன',
    );
  }

  String boardLanguageBadge(String boardLanguage) {
    final langName = switch (boardLanguage) {
      'si' => 'සිංහල',
      'ta' => 'தமிழ்',
      _ => 'English',
    };
    return _pick('Board: $langName', 'Board: $langName', 'Board: $langName');
  }
}
