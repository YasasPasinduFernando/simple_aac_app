import '../models/aac_card_model.dart';
import 'starter_pack_service.dart';

enum CardSearchMatchRank {
  exact,
  prefix,
  substring,
}

class CardSearchResult {
  final AACCard card;
  final CardSearchMatchRank rank;
  final String? matchedAlternateText;

  const CardSearchResult({
    required this.card,
    required this.rank,
    this.matchedAlternateText,
  });
}

/// Offline, Unicode-safe, literal multilingual card search across EN/SI/TA labels.
class CardSearchService {
  static String normalizeQuery(String raw) {
    return raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  /// Searches [allCards] recursively across English, Sinhala, Tamil, and category
  /// fields independently of [boardLanguage], preserving legitimate duplicate copies
  /// with unique IDs and ranking exact > prefix > substring in board order.
  static List<CardSearchResult> searchCards({
    required List<AACCard> allCards,
    required String query,
    required String boardLanguage,
  }) {
    final normalized = normalizeQuery(query);
    final exactMatches = <CardSearchResult>[];
    final prefixMatches = <CardSearchResult>[];
    final substringMatches = <CardSearchResult>[];
    final tokens = normalized.isEmpty ? const <String>[] : normalized.split(' ');

    void visit(AACCard card) {
      final isStarterContainer = card.id == StarterPackService.starterPackRootId;
      if (!isStarterContainer && card.label.trim().isNotEmpty) {
        if (normalized.isEmpty) {
          exactMatches.add(
            CardSearchResult(card: card, rank: CardSearchMatchRank.exact),
          );
        } else {
          final match = _evaluateCard(
            card: card,
            normalizedQuery: normalized,
            tokens: tokens,
            boardLanguage: boardLanguage,
          );
          if (match != null) {
            switch (match.rank) {
              case CardSearchMatchRank.exact:
                exactMatches.add(match);
              case CardSearchMatchRank.prefix:
                prefixMatches.add(match);
              case CardSearchMatchRank.substring:
                substringMatches.add(match);
            }
          }
        }
      }
      for (final sub in card.subCards) {
        visit(sub);
      }
    }

    for (final c in allCards) {
      visit(c);
    }

    if (normalized.isEmpty) return exactMatches;
    return [
      ...exactMatches,
      ...prefixMatches,
      ...substringMatches,
    ];
  }

  static CardSearchResult? _evaluateCard({
    required AACCard card,
    required String normalizedQuery,
    required List<String> tokens,
    required String boardLanguage,
  }) {
    final fields = <({String lang, String raw, String norm})>[];

    void addField(String lang, String? raw) {
      final trimmed = raw?.trim() ?? '';
      if (trimmed.isEmpty) return;
      fields.add((lang: lang, raw: trimmed, norm: normalizeQuery(trimmed)));
    }

    addField('en', card.label);
    addField('si', card.labelSinhala);
    addField('ta', card.labelTamil);
    addField('category', card.category);

    CardSearchMatchRank? bestRank;
    String? matchedAlt;

    for (final f in fields) {
      CardSearchMatchRank? rank;
      if (f.norm == normalizedQuery) {
        rank = CardSearchMatchRank.exact;
      } else if (f.norm.startsWith(normalizedQuery)) {
        rank = CardSearchMatchRank.prefix;
      } else if (f.norm.contains(normalizedQuery)) {
        rank = CardSearchMatchRank.substring;
      }

      if (rank != null) {
        if (bestRank == null || rank.index < bestRank.index) {
          bestRank = rank;
          if (f.lang != boardLanguage && f.lang != 'category') {
            matchedAlt = f.raw;
          } else if (f.lang == boardLanguage) {
            matchedAlt = null;
          }
        }
      }
    }

    if (bestRank == null && tokens.length > 1) {
      final combined = fields.map((f) => f.norm).join(' ');
      if (tokens.every((t) => combined.contains(t))) {
        bestRank = CardSearchMatchRank.substring;
        for (final f in fields) {
          if (f.lang != boardLanguage &&
              f.lang != 'category' &&
              tokens.any((t) => f.norm.contains(t))) {
            matchedAlt = f.raw;
            break;
          }
        }
      }
    }

    if (bestRank == null) return null;

    return CardSearchResult(
      card: card,
      rank: bestRank,
      matchedAlternateText: matchedAlt,
    );
  }
}
