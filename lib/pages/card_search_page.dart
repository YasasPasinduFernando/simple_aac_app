import 'package:flutter/material.dart';

import '../models/aac_card_model.dart';
import '../services/app_localization_service.dart';
import '../services/card_search_service.dart';
import '../services/starter_pack_service.dart';
import '../utils/card_image.dart';
import '../utils/card_search_strings.dart';
import '../widgets/dialog_scrollbar.dart';

/// Adaptive, keyboard-aware, offline multilingual Card Search route.
class CardSearchPage extends StatefulWidget {
  final List<AACCard> allCards;
  final String boardLanguage;
  final String? appLanguage;
  final int gridColumns;
  final Future<void> Function(AACCard card) onSpeakCard;

  const CardSearchPage({
    Key? key,
    required this.allCards,
    required this.boardLanguage,
    this.appLanguage,
    required this.gridColumns,
    required this.onSpeakCard,
  }) : super(key: key);

  @override
  State<CardSearchPage> createState() => _CardSearchPageState();
}

class _CardSearchPageState extends State<CardSearchPage> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  late final ScrollController _scrollController;
  late List<CardSearchResult> _results;
  String? _speakingCardKey;

  CardSearchStrings get _s =>
      CardSearchStrings(widget.appLanguage ?? AppLocalization.appLanguage);

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();
    _scrollController = ScrollController();
    _results = CardSearchService.searchCards(
      allCards: widget.allCards,
      query: '',
      boardLanguage: widget.boardLanguage,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _results = CardSearchService.searchCards(
        allCards: widget.allCards,
        query: value,
        boardLanguage: widget.boardLanguage,
      );
    });
  }

  void _clearQuery() {
    _controller.clear();
    _onQueryChanged('');
  }

  Future<void> _handleSpeak(CardSearchResult item, String itemKey) async {
    setState(() => _speakingCardKey = itemKey);
    try {
      await widget.onSpeakCard(item.card);
    } finally {
      if (mounted) {
        setState(() => _speakingCardKey = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final mq = MediaQuery.of(context);
    final isLandscape = mq.orientation == Orientation.landscape;
    final isKeyboardVisible = mq.viewInsets.bottom > 100;
    final compactLandscape = isLandscape && isKeyboardVisible;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        toolbarHeight: compactLandscape ? 46 : 56,
        title: Text(
          _s.title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: compactLandscape ? 17 : 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _s.boardLanguageBadge(widget.boardLanguage),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                compactLandscape ? 6 : 10,
                16,
                compactLandscape ? 6 : 8,
              ),
              child: TextField(
                key: const ValueKey('card_search_text_field'),
                controller: _controller,
                focusNode: _focusNode,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onQueryChanged,
                onSubmitted: (_) => _focusNode.unfocus(),
                decoration: InputDecoration(
                  isDense: compactLandscape,
                  hintText: _s.hintText,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          key: const ValueKey('card_search_clear_btn'),
                          tooltip: _s.clearLabel,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: _clearQuery,
                        )
                      : null,
                  filled: true,
                  fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Row(
                children: [
                  Text(
                    _s.resultsCount(_results.length),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: _results.isEmpty
                  ? _buildEmptyState(theme, cs)
                  : compactLandscape
                      ? _buildCompactList(theme, cs)
                      : _buildResponsiveGrid(theme, cs, mq.size.width),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme cs) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: 42, color: cs.onSurfaceVariant),
            const SizedBox(height: 10),
            Text(
              _s.noResultsTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _s.noResultsBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            if (_controller.text.isNotEmpty) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: FilledButton.tonal(
                  onPressed: _clearQuery,
                  child: Text(_s.clearLabel),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCompactList(ThemeData theme, ColorScheme cs) {
    return DialogScrollbar(
      controller: _scrollController,
      child: ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: _results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = _results[index];
        final card = item.card;
        final itemKey = 'search_result_${index}_${card.id}';
        final label = card.getLabel(widget.boardLanguage);
        final cardColor = Color(StarterPackService.resolveCardColorValue(card));
        final subtitleParts = <String>[
          if (card.category.trim().isNotEmpty) card.category.trim(),
          if (item.matchedAlternateText != null) item.matchedAlternateText!,
        ];

        return Card(
          key: ValueKey(itemKey),
          margin: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _handleSpeak(item, itemKey),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: (card.imagePath != null &&
                              card.imagePath!.trim().isNotEmpty)
                          ? buildCardImage(
                              card.imagePath!,
                              fit: BoxFit.cover,
                              targetLogicalWidth: 52,
                              devicePixelRatio:
                                  MediaQuery.devicePixelRatioOf(context),
                            )
                          : const Icon(Icons.image_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (subtitleParts.isNotEmpty)
                            Text(
                              subtitleParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      _speakingCardKey == itemKey
                          ? Icons.graphic_eq_rounded
                          : Icons.volume_up_rounded,
                      color: cs.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      ),
    );
  }

  Widget _buildResponsiveGrid(
    ThemeData theme,
    ColorScheme cs,
    double availableWidth,
  ) {
    final cols = availableWidth >= 900
        ? 4
        : availableWidth >= 600
            ? 3
            : widget.gridColumns.clamp(2, 3);

    return DialogScrollbar(
      controller: _scrollController,
      child: GridView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.92,
      ),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        final card = item.card;
        final itemKey = 'search_result_${index}_${card.id}';
        final label = card.getLabel(widget.boardLanguage);
        final cardColor = Color(StarterPackService.resolveCardColorValue(card));
        final subtitleParts = <String>[
          if (card.category.trim().isNotEmpty) card.category.trim(),
          if (item.matchedAlternateText != null) item.matchedAlternateText!,
        ];

        return Card(
          key: ValueKey(itemKey),
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _handleSpeak(item, itemKey),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    color: cardColor,
                    child: (card.imagePath != null &&
                            card.imagePath!.trim().isNotEmpty)
                        ? buildCardImage(
                            card.imagePath!,
                            fit: BoxFit.cover,
                            targetLogicalWidth: availableWidth / cols,
                            devicePixelRatio:
                                MediaQuery.devicePixelRatioOf(context),
                          )
                        : const Icon(Icons.image_outlined, size: 36),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (subtitleParts.isNotEmpty)
                              Text(
                                subtitleParts.join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        _speakingCardKey == itemKey
                            ? Icons.graphic_eq_rounded
                            : Icons.volume_up_rounded,
                        size: 20,
                        color: cs.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      ),
    );
  }
}
