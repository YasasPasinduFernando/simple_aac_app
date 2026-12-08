import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/image_search_result.dart';
import '../services/app_localization_service.dart';
import '../services/network_policy_service.dart';
import '../services/openverse_search_provider.dart';
import '../services/tutorial_service.dart';
import '../utils/tutorial_strings.dart';
import 'styled_dialog_header.dart';

class SmartImageSearchDialog extends StatefulWidget {
  final String initialQuery;
  final String cardId;
  final String language;

  const SmartImageSearchDialog({
    Key? key,
    required this.initialQuery,
    required this.cardId,
    this.language = 'en',
  }) : super(key: key);

  @override
  State<SmartImageSearchDialog> createState() => _SmartImageSearchDialogState();
}

enum _ResultFilter { all, photos, gifs, symbols }

class _SmartImageSearchDialogState extends State<SmartImageSearchDialog> {
  late final TextEditingController _searchController;
  final OpenverseSearchProvider _searchProvider = OpenverseSearchProvider();

  StreamSubscription<List<ImageSearchResult>>? _searchSub;
  bool _isLoading = false;
  bool _isRefining = false;
  bool _isDownloading = false;
  String? _errorMessage;
  List<ImageSearchResult> _results = [];
  ImageSearchResult? _selectedImage;
  _ResultFilter _filter = _ResultFilter.all;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    if (NetworkPolicyService.instance.isOnlineEnabled && widget.initialQuery.trim().isNotEmpty) {
      _executeSearch(widget.initialQuery);
    }
  }

  @override
  void dispose() {
    _searchSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _localizeSearchError(Object e) {
    final s = AppStrings.current;
    if (e is OfflineModeException) {
      return s.t('smartSearch.offlineTitle');
    }
    if (e is SearchRateLimitException) {
      return s.t('smartSearch.error.rateLimit');
    }
    final msg = e.toString().toLowerCase();
    if (msg.contains('timed out') || msg.contains('timeout')) {
      return s.t('smartSearch.error.timeout');
    }
    if (msg.contains('too large') || msg.contains('15 mb')) {
      return s.t('smartSearch.error.tooLarge');
    }
    if (msg.contains('empty') || msg.contains('unsupported')) {
      return s.t('smartSearch.error.unsupportedImage');
    }
    if (msg.contains('http ') ||
        msg.contains('status ') ||
        msg.contains('unavailable')) {
      return s.t('smartSearch.error.providerUnavailable');
    }
    if (msg.contains('internet') ||
        msg.contains('socket') ||
        msg.contains('connect')) {
      return s.t('smartSearch.error.noInternet');
    }
    return s.t('smartSearch.error.providerUnavailable');
  }

  Future<void> _executeSearch(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return;

    await _searchSub?.cancel();

    if (!NetworkPolicyService.instance.isOnlineEnabled) {
      setState(() {
        _errorMessage = AppStrings.current.t('smartSearch.offlineTitle');
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _isRefining = true;
      _errorMessage = null;
      _results = [];
      _selectedImage = null;
      _filter = _ResultFilter.all;
    });

    _searchSub = _searchProvider.searchImagesStream(cleanQuery).listen(
      (items) {
        if (!mounted) return;
        setState(() {
          _results = items;
          // Drop blocking spinner as soon as first batch arrives (~0.5s).
          if (items.isNotEmpty) {
            _isLoading = false;
          }
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isRefining = false;
          if (_results.isEmpty) {
            _errorMessage = _localizeSearchError(e);
          }
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isRefining = false;
          if (_results.isEmpty && _errorMessage == null) {
            _errorMessage = AppStrings.current.t(
              'smartSearch.noResults',
              {'query': cleanQuery},
            );
          }
        });
      },
    );
  }

  Future<void> _confirmAndDownloadImage(ImageSearchResult result) async {
    setState(() {
      _isDownloading = true;
    });

    try {
      final localPath = await _searchProvider.downloadAndPersistImage(
        result.imageUrl,
        cardId: widget.cardId,
      );
      if (mounted) {
        Navigator.pop(context, localPath);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_localizeSearchError(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final colorScheme = Theme.of(context).colorScheme;
    final isOnline = NetworkPolicyService.instance.isOnlineEnabled;
    final dialogWidth = (media.width - 32).clamp(280.0, 580.0);
    final availableHeight = (media.height - viewInsetsBottom).clamp(180.0, media.height);
    final dialogHeight = (availableHeight * 0.86).clamp(180.0, 680.0);

    final s = AppStrings.current;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              StyledDialogHeader(
                iconWidget: SmartSearchIcon(
                  size: 22,
                  color: colorScheme.primary,
                ),
                title: s.t('smartSearch.title'),
                subtitle: s.t('smartSearch.subtitle'),
                trailing: IconButton(
                  tooltip: s.t('common.close'),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const Divider(height: 18),

              if (!isOnline) ...[
                _buildOfflineWarning(context),
              ] else ...[
                // Search Input Box
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: s.t('smartSearch.searchHint'),
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: s.t('common.clear'),
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          filled: true,
                          fillColor: colorScheme.surfaceContainerLowest,
                        ),
                        onSubmitted: _executeSearch,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(76, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isLoading
                          ? null
                          : () => _executeSearch(_searchController.text),
                      child: Text(s.t('smartSearch.searchBtn')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Content Area
                Expanded(
                  child: _isDownloading
                      ? _buildDownloadingState()
                      : _isLoading
                          ? _buildLoadingState()
                          : _errorMessage != null
                              ? _buildErrorState()
                              : _selectedImage != null
                                  ? _buildConfirmationView(_selectedImage!)
                                  : _buildResultsGrid(dialogWidth),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCenteredStatus(List<Widget> children) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }

  Widget _buildOfflineWarning(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final s = AppStrings.current;
    return Expanded(
      child: _buildCenteredStatus([
        Icon(Icons.wifi_off_rounded, size: 52, color: colorScheme.outline),
        const SizedBox(height: 12),
        Text(
          s.t('smartSearch.offlineTitle'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          s.t('smartSearch.offlineBody'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant, height: 1.4),
        ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.wifi_rounded),
              label: Text(s.t('smartSearch.enableOnlineBtn')),
              onPressed: () async {
                await NetworkPolicyService.instance.setOnlineEnabled(true);
                if (!mounted) return;
                setState(() {
                  _errorMessage = null;
                });
                if (_searchController.text.trim().isNotEmpty) {
                  await _executeSearch(_searchController.text);
                }
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.close_rounded),
              label: Text(s.t('common.close')),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ]),
    );
  }

  Widget _buildLoadingState() {
    final colorScheme = Theme.of(context).colorScheme;
    return _buildCenteredStatus([
      const CircularProgressIndicator(),
      const SizedBox(height: 16),
      Text(
        AppStrings.current.t('smartSearch.searching'),
        textAlign: TextAlign.center,
        style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
      ),
    ]);
  }

  Widget _buildDownloadingState() {
    final colorScheme = Theme.of(context).colorScheme;
    final s = AppStrings.current;
    return _buildCenteredStatus([
      const CircularProgressIndicator(color: Colors.green),
      const SizedBox(height: 16),
      Text(
        s.t('smartSearch.downloading'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
      ),
      const SizedBox(height: 4),
      Text(
        s.t('smartSearch.worksOfflineForever'),
        textAlign: TextAlign.center,
        style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
      ),
    ]);
  }

  static const MethodChannel _platformChannel = MethodChannel('aac_backup');

  Future<void> _openGoogleImagesInBrowser() async {
    if (!NetworkPolicyService.instance.isOnlineEnabled) return;
    final clean = _searchController.text.trim();
    final url = 'https://www.google.com/search?tbm=isch&safe=active'
        '${clean.isNotEmpty ? '&q=${Uri.encodeComponent(clean)}' : ''}';
    try {
      await _platformChannel.invokeMethod('openExternalUrl', {'url': url});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.current.t('smartSearch.browserFailed')),
          ),
        );
      }
    }
  }

  Widget _buildErrorState() {
    final s = AppStrings.current;
    return _buildCenteredStatus([
      Icon(Icons.search_off_rounded, size: 48, color: Colors.amber.shade700),
      const SizedBox(height: 12),
      Text(
        _errorMessage ?? s.t('smartSearch.noResults', {'query': _searchController.text.trim()}),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
      const SizedBox(height: 16),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.tonalIcon(
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(s.t('smartSearch.retrySearch')),
            onPressed: () => _executeSearch(_searchController.text),
          ),
          if (NetworkPolicyService.instance.isOnlineEnabled)
            OutlinedButton.icon(
              icon: const Icon(Icons.travel_explore_rounded, size: 18),
              label: Text(s.t('smartSearch.googleImages')),
              onPressed: _openGoogleImagesInBrowser,
            ),
        ],
      ),
    ]);
  }

  Widget _buildResultsGrid(double dialogWidth) {
    final colorScheme = Theme.of(context).colorScheme;
    final s = AppStrings.current;
    if (_results.isEmpty) {
      return Center(
        child: Text(
          s.t('smartSearch.emptyPrompt'),
          textAlign: TextAlign.center,
          style: TextStyle(color: colorScheme.onSurfaceVariant),
        ),
      );
    }

    if (!NetworkPolicyService.instance.isOnlineEnabled) {
      return const SizedBox.shrink();
    }

    final columns = dialogWidth > 460 ? 4 : 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (TutorialService.instance.isTourActive) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F2FD),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF90CAF9)),
            ),
            child: Row(
              children: [
                const Icon(Icons.touch_app_rounded, size: 18, color: Color(0xFF1565C0)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    TutorialStrings.getSearchPickImageHint(widget.language),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1565C0),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip(
                filter: _ResultFilter.all,
                label: s.t('smartSearch.filterAll', {'count': '${_results.length}'}),
                icon: Icons.apps_rounded,
              ),
              const SizedBox(width: 6),
              _buildFilterChip(
                filter: _ResultFilter.photos,
                label: s.t('smartSearch.filterPhotos', {'count': '${_results.where((r) => r.isPhoto).length}'}),
                icon: Icons.photo_outlined,
              ),
              const SizedBox(width: 6),
              _buildFilterChip(
                filter: _ResultFilter.gifs,
                label: s.t('smartSearch.filterGifs', {'count': '${_results.where((r) => r.isGif).length}'}),
                icon: Icons.gif_box_rounded,
              ),
              const SizedBox(width: 6),
              _buildFilterChip(
                filter: _ResultFilter.symbols,
                label: s.t('smartSearch.filterSymbols', {'count': '${_results.where((r) => r.isSymbol).length}'}),
                icon: Icons.accessibility_new_rounded,
              ),
              const SizedBox(width: 6),
              ActionChip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  Icons.travel_explore_rounded,
                  size: 15,
                  color: colorScheme.primary,
                ),
                label: Text(
                  s.t('smartSearch.filterGoogle'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
                onPressed: _openGoogleImagesInBrowser,
              ),
            ],
          ),
        ),
        if (_isRefining) ...[
          const SizedBox(height: 6),
          const ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(2)),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: Builder(
            builder: (context) {
              final filtered = switch (_filter) {
                _ResultFilter.all => _results,
                _ResultFilter.photos => _results.where((r) => r.isPhoto).toList(),
                _ResultFilter.gifs => _results.where((r) => r.isGif).toList(),
                _ResultFilter.symbols => _results.where((r) => r.isSymbol).toList(),
              };
              if (filtered.isEmpty) {
                return Center(
                  child: Text(
                    s.t('smartSearch.noFilterResults'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                );
              }
              return GridView.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.0,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  final isFreeDomain = item.isPublicDomainOrCc0;
                  final badgeLabel = item.isSymbol
                      ? 'AAC'
                      : (item.isGif
                          ? 'GIF'
                          : (item.creator == 'Wikipedia' ? 'PHOTO' : item.license.toUpperCase()));
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() {
                        _selectedImage = item;
                      });
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        // White canvas keeps black-line transparent ARASAAC PNGs crisp in Dark Mode.
                        color: item.isSymbol ? Colors.white : colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                        border: (TutorialService.instance.isTourActive && index == 0)
                            ? Border.all(color: const Color(0xFF1976D2), width: 2.5)
                            : Border.all(color: colorScheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (TutorialService.instance.isTourActive && index == 0)
                            Positioned(
                              top: 4,
                              right: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1976D2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.touch_app,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      s.t('smartSearch.pickBadge'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Padding(
                            padding: EdgeInsets.all(item.isSymbol ? 6 : 0),
                            child: Image.network(
                              item.thumbnail,
                              headers: OpenverseSearchProvider.mediaHeaders,
                              fit: item.isSymbol ? BoxFit.contain : BoxFit.cover,
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.grey.shade400,
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.broken_image_outlined,
                                size: 28,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.65),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: item.isSymbol
                                          ? Colors.lightBlueAccent
                                          : (item.isGif
                                              ? Colors.purpleAccent
                                              : (isFreeDomain
                                                  ? Colors.greenAccent
                                                  : Colors.amberAccent)),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      badgeLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required _ResultFilter filter,
    required String label,
    required IconData icon,
  }) {
    final selected = _filter == filter;
    final colorScheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      avatar: Icon(
        icon,
        size: 15,
        color: selected ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      onSelected: (_) => setState(() => _filter = filter),
    );
  }

  Widget _buildConfirmationView(ImageSearchResult item) {
    final colorScheme = Theme.of(context).colorScheme;
    final isFreeDomain = item.isPublicDomainOrCc0;
    final s = AppStrings.current;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (TutorialService.instance.isTourActive) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFA5D6A7)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.download_done_rounded, size: 18, color: Color(0xFF2E7D32)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      TutorialStrings.getSearchSaveOfflineHint(widget.language),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Row(
            children: [
              IconButton(
                tooltip: s.t('smartSearch.backToResults'),
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () {
                  setState(() {
                    _selectedImage = null;
                  });
                },
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('smartSearch.confirmTitle'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    Text(
                      item.isGif
                          ? s.t('smartSearch.gifPreviewSub')
                          : s.t('smartSearch.photoPreviewSub'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: item.isGif ? Colors.purple.shade300 : Colors.grey,
                        fontWeight: item.isGif ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 200,
            padding: EdgeInsets.all(item.isSymbol ? 12 : 0),
            decoration: BoxDecoration(
              color: item.isSymbol ? Colors.white : colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: NetworkPolicyService.instance.isOnlineEnabled
                ? Image.network(
                    item.imageUrl,
                    headers: OpenverseSearchProvider.mediaHeaders,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(child: CircularProgressIndicator());
                    },
                    errorBuilder: (_, __, ___) => Image.network(
                      item.thumbnail,
                      headers: OpenverseSearchProvider.mediaHeaders,
                      fit: BoxFit.contain,
                    ),
                  )
                : Center(
                    child: Icon(Icons.wifi_off_rounded, size: 40, color: colorScheme.outline),
                  ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (item.isGif) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.purple.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.purple.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          'ANIMATED GIF',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.purple.shade200
                                : Colors.purple.shade800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isFreeDomain
                            ? Colors.green.withValues(alpha: 0.14)
                            : Colors.amber.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isFreeDomain
                              ? Colors.green.withValues(alpha: 0.5)
                              : Colors.amber.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        item.license.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isFreeDomain
                              ? (Theme.of(context).brightness == Brightness.dark
                                  ? Colors.green.shade300
                                  : Colors.green.shade800)
                              : (Theme.of(context).brightness == Brightness.dark
                                  ? Colors.amber.shade300
                                  : Colors.amber.shade900),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.t('smartSearch.byCreator', {'creator': item.creator}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _selectedImage = null;
                    });
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      s.t('smartSearch.pickAnother'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  icon: const Icon(Icons.download_done_rounded, size: 18),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      s.t('smartSearch.saveOffline'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    side: TutorialService.instance.isTourActive
                        ? const BorderSide(color: Color(0xFFC8E6C9), width: 2)
                        : null,
                    elevation: TutorialService.instance.isTourActive ? 4 : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _confirmAndDownloadImage(item),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
