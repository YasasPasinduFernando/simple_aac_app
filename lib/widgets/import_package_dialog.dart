import 'dart:io';

import 'package:flutter/material.dart';

import '../models/aac_card_model.dart';
import '../services/card_package_service.dart';
import '../utils/nearby_sharing_strings.dart';
import 'dialog_scrollbar.dart';
import 'styled_dialog_header.dart';

class ImportPackageDecision {
  final ImportDestinationMode destinationMode;
  final String? targetFolderId;
  final String? separateFolderName;
  final DuplicatePolicy duplicatePolicy;

  const ImportPackageDecision({
    required this.destinationMode,
    this.targetFolderId,
    this.separateFolderName,
    required this.duplicatePolicy,
  });
}

class _FolderEntry {
  final AACCard folder;
  final String breadcrumb;

  const _FolderEntry({required this.folder, required this.breadcrumb});
}

/// Preview and confirmation dialog for safely importing a `.simpleaac.zip` card package.
class ImportPackageDialog extends StatefulWidget {
  final CardPackagePreview preview;
  final List<AACCard> currentCards;
  final String language;

  const ImportPackageDialog({
    Key? key,
    required this.preview,
    required this.currentCards,
    required this.language,
  }) : super(key: key);

  static Future<ImportPackageDecision?> show(
    BuildContext context, {
    required CardPackagePreview preview,
    required List<AACCard> currentCards,
    required String language,
  }) {
    return showDialog<ImportPackageDecision>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ImportPackageDialog(
        preview: preview,
        currentCards: currentCards,
        language: language,
      ),
    );
  }

  @override
  State<ImportPackageDialog> createState() => _ImportPackageDialogState();
}

class _ImportPackageDialogState extends State<ImportPackageDialog> {
  late ImportDestinationMode _destinationMode;
  String? _selectedFolderId;
  DuplicatePolicy _duplicatePolicy = DuplicatePolicy.skipDuplicates;
  late int _duplicateCount;
  late int _newCount;
  bool _isRecalculating = false;
  bool _isChoosingDestination = false;
  String _searchQuery = '';
  late final TextEditingController _folderNameController;
  late final TextEditingController _searchController;
  late final ScrollController _mainScrollController;
  late final ScrollController _destScrollController;
  late final List<_FolderEntry> _availableFolders;

  NearbySharingStrings get _s => NearbySharingStrings(widget.language);

  @override
  void initState() {
    super.initState();
    _availableFolders = _collectFolders(widget.currentCards);
    final isSingleRootFolder = widget.preview.rootItemCount == 1 &&
        widget.preview.rootCards.first.isFolder;
    final isSingleStandaloneCard = widget.preview.isSingleStandaloneCard;
    _destinationMode = isSingleStandaloneCard
        ? ImportDestinationMode.managedImports
        : (isSingleRootFolder
            ? ImportDestinationMode.homeRoot
            : ImportDestinationMode.separateFolder);
    _selectedFolderId =
        _availableFolders.isNotEmpty ? _availableFolders.first.folder.id : null;
    _duplicateCount = widget.preview.duplicateCount;
    _newCount = widget.preview.newCardCount;

    final String defaultName;
    if (widget.preview.rootItemCount == 1 &&
        widget.preview.rootCards.isNotEmpty &&
        widget.preview.rootCards.first.getLabel(widget.language).trim().isNotEmpty) {
      defaultName = widget.preview.rootCards.first.getLabel(widget.language).trim();
    } else {
      defaultName = CardPackageService.sanitizeUserFacingPackageName(
        widget.preview.packageName,
      );
    }
    _folderNameController = TextEditingController(
      text: defaultName.isEmpty ? 'Imported Cards' : defaultName,
    );
    _searchController = TextEditingController();
    _mainScrollController = ScrollController();
    _destScrollController = ScrollController();

    if (_destinationMode != ImportDestinationMode.homeRoot) {
      _recalculateDuplicates();
    }
  }

  @override
  void dispose() {
    _folderNameController.dispose();
    _searchController.dispose();
    _mainScrollController.dispose();
    _destScrollController.dispose();
    super.dispose();
  }

  List<_FolderEntry> _collectFolders(List<AACCard> cards) {
    final result = <_FolderEntry>[];
    void walk(AACCard c, List<String> ancestors) {
      if (c.isFolder) {
        final label = c.getLabel(widget.language);
        final path = [...ancestors, label].join(' / ');
        result.add(_FolderEntry(folder: c, breadcrumb: 'Home / $path'));
        for (final sub in c.subCards) {
          walk(sub, [...ancestors, label]);
        }
      }
    }

    for (final c in cards) {
      walk(c, const []);
    }
    return result;
  }

  Future<void> _recalculateDuplicates() async {
    setState(() => _isRecalculating = true);
    try {
      final dups = await CardPackageService.countDuplicatesForDestination(
        incomingCards: widget.preview.rootCards,
        currentCards: widget.currentCards,
        destinationMode: _destinationMode,
        targetFolderId: _selectedFolderId,
        stagingDir: Directory(widget.preview.stagingDirPath),
        assetFallbacks: widget.preview.assetFallbacks,
        assetHashes: widget.preview.assetHashes,
      );
      if (!mounted) return;
      setState(() {
        _duplicateCount = dups;
        _newCount = widget.preview.rootItemCount - dups;
        _isRecalculating = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isRecalculating = false);
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _importsTitle() {
    switch (widget.language) {
      case 'Sinhala':
        return 'ආයාත';
      case 'Tamil':
        return 'இறக்குமதிகள்';
      default:
        return 'Imports';
    }
  }

  String _importsSubtitle() {
    switch (widget.language) {
      case 'Sinhala':
        return 'ආයාත කළ කාඩ්පත් එකට තබන්න';
      case 'Tamil':
        return 'இறக்குமதி செய்யப்பட்ட அட்டைகளை ஒன்றாக வைக்கவும்';
      default:
        return 'Keep imported cards together';
    }
  }

  String _selectedDestinationTitle() {
    switch (_destinationMode) {
      case ImportDestinationMode.managedImports:
        return _importsTitle();
      case ImportDestinationMode.homeRoot:
        return 'Home';
      case ImportDestinationMode.separateFolder:
        final name = _folderNameController.text.trim();
        return name.isEmpty ? 'Separate Imported Folder' : 'New folder: $name';
      case ImportDestinationMode.existingFolder:
        final match = _availableFolders
            .where((e) => e.folder.id == _selectedFolderId)
            .firstOrNull;
        return match?.breadcrumb ?? 'Existing Folder';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    final hasKnownHeight = mq.size.height > 0;
    final isTight =
        hasKnownHeight && (mq.size.height - mq.viewInsets.bottom < 480);
    if (_isChoosingDestination) {
      return _buildDestinationPickerDialog(colorScheme, isTight: isTight);
    }

    final p = widget.preview;
    final effectiveNew = _duplicatePolicy == DuplicatePolicy.importAsCopy
        ? p.rootItemCount
        : _newCount;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: isTight ? 8 : 20,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: constraints.maxHeight,
            ),
            child: DialogScrollbar(
              controller: _mainScrollController,
              child: SingleChildScrollView(
                controller: _mainScrollController,
                padding: EdgeInsets.fromLTRB(
                  20,
                  isTight ? 14 : 20,
                  20,
                  isTight ? 12 : 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StyledDialogHeader(
                      icon: Icons.download_for_offline_rounded,
                      title: 'Import Shared Cards',
                      subtitle: p.packageName,
                    ),
                    SizedBox(height: isTight ? 12 : 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p.totalCardCount} ${p.totalCardCount == 1 ? "card" : "cards"}'
                      '${p.totalFolderCount > 0 ? " • ${p.totalFolderCount} ${p.totalFolderCount == 1 ? "folder" : "folders"}" : ""}'
                      ' • ${p.mediaCount} media • ${_formatBytes(p.estimatedBytes)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isRecalculating
                          ? 'Checking destination...'
                          : '$effectiveNew new item(s) to add'
                              '${_duplicatePolicy == DuplicatePolicy.skipDuplicates && _duplicateCount > 0 ? " • $_duplicateCount exact duplicate(s) skipped" : ""}',
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Destination',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Material(
                color:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  key: const ValueKey('import_pkg_choose_dest_btn'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _isChoosingDestination = true),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Icon(
                            _destinationMode == ImportDestinationMode.homeRoot
                                ? Icons.home_rounded
                                : Icons.folder_rounded,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedDestinationTitle(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                Text(
                                  'Tap to change where cards are added',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: colorScheme.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_duplicateCount > 0) ...[
                const Divider(height: 20),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Import as Copy'),
                  subtitle: const Text(
                    'Off: skip exact duplicates. On: keep an extra copy.',
                  ),
                  value: _duplicatePolicy == DuplicatePolicy.importAsCopy,
                  onChanged: (val) {
                    setState(() {
                      _duplicatePolicy = val
                          ? DuplicatePolicy.importAsCopy
                          : DuplicatePolicy.skipDuplicates;
                    });
                  },
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Importing adds content to your board and never replaces existing cards or global settings.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
                    SizedBox(height: isTight ? 12 : 16),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(null),
                          child: const Text('Cancel'),
                        ),
                        FilledButton.icon(
                          key: const ValueKey('import_pkg_confirm_btn'),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Import Now'),
                          onPressed: _isRecalculating
                              ? null
                              : () => Navigator.of(context).pop(
                                    ImportPackageDecision(
                                      destinationMode: _destinationMode,
                                      targetFolderId: _selectedFolderId,
                                      separateFolderName:
                                          _folderNameController.text.trim(),
                                      duplicatePolicy: _duplicatePolicy,
                                    ),
                                  ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDestinationPickerDialog(
    ColorScheme colorScheme, {
    required bool isTight,
  }) {
    final query = _searchQuery.trim().toLowerCase();
    final filteredFolders = query.isEmpty
        ? _availableFolders
        : _availableFolders
            .where((f) =>
                f.folder.getLabel(widget.language).toLowerCase().contains(query) ||
                f.breadcrumb.toLowerCase().contains(query))
            .toList();

    final headerWidget = StyledDialogHeader(
      icon: Icons.folder_open_rounded,
      title: _s.chooseDestinationTitle,
      subtitle: _s.chooseDestinationSubtitle,
    );

    final searchWidget = _availableFolders.isNotEmpty
        ? TextField(
            key: const ValueKey('import_pkg_folder_search'),
            controller: _searchController,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              hintText: _s.searchFoldersHint,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          )
        : null;

    final optionsWidgets = <Widget>[
      if (widget.preview.isSingleStandaloneCard) ...[
        _DestinationOptionCard(
          icon: Icons.folder_special_rounded,
          title: _importsTitle(),
          subtitle: _importsSubtitle(),
          selected: _destinationMode == ImportDestinationMode.managedImports,
          onTap: () => setState(() {
            _destinationMode = ImportDestinationMode.managedImports;
          }),
        ),
        const SizedBox(height: 8),
      ],
      _DestinationOptionCard(
        icon: Icons.home_rounded,
        title: 'Home',
        subtitle: 'Main communication board',
        selected: _destinationMode == ImportDestinationMode.homeRoot,
        onTap: () => setState(() {
          _destinationMode = ImportDestinationMode.homeRoot;
        }),
      ),
      const SizedBox(height: 8),
      _DestinationOptionCard(
        icon: Icons.create_new_folder_rounded,
        title: 'Separate Imported Folder',
        subtitle: 'Create a new folder on Home',
        selected: _destinationMode == ImportDestinationMode.separateFolder,
        onTap: () => setState(() {
          _destinationMode = ImportDestinationMode.separateFolder;
        }),
      ),
      if (_destinationMode == ImportDestinationMode.separateFolder) ...[
        const SizedBox(height: 8),
        TextField(
          controller: _folderNameController,
          decoration: InputDecoration(
            isDense: true,
            labelText: 'New folder name',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
      if (filteredFolders.isNotEmpty) ...[
        const SizedBox(height: 10),
        ...filteredFolders.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _DestinationOptionCard(
              icon: Icons.folder_rounded,
              title: entry.folder.getLabel(widget.language),
              subtitle: entry.breadcrumb,
              selected:
                  _destinationMode == ImportDestinationMode.existingFolder &&
                      _selectedFolderId == entry.folder.id,
              onTap: () => setState(() {
                _destinationMode = ImportDestinationMode.existingFolder;
                _selectedFolderId = entry.folder.id;
              }),
            ),
          ),
        ),
      ],
    ];

    final actionsWidget = Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        TextButton(
          onPressed: () => setState(() => _isChoosingDestination = false),
          child: Text(_s.back),
        ),
        FilledButton(
          key: const ValueKey('import_pkg_use_dest_btn'),
          onPressed: () {
            setState(() => _isChoosingDestination = false);
            _recalculateDuplicates();
          },
          child: Text(_s.useSelectedDestination),
        ),
      ],
    );

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: isTight ? 8 : 20,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: constraints.maxHeight,
            ),
            child: isTight
                ? DialogScrollbar(
                    controller: _destScrollController,
                    child: SingleChildScrollView(
                      controller: _destScrollController,
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          headerWidget,
                          const SizedBox(height: 10),
                          if (searchWidget != null) ...[
                            searchWidget,
                            const SizedBox(height: 10),
                          ],
                          ...optionsWidgets,
                          const SizedBox(height: 10),
                          actionsWidget,
                        ],
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        headerWidget,
                        const SizedBox(height: 14),
                        if (searchWidget != null) ...[
                          searchWidget,
                          const SizedBox(height: 10),
                        ],
                        Flexible(
                          child: DialogScrollbar(
                            controller: _destScrollController,
                            child: SingleChildScrollView(
                              controller: _destScrollController,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: optionsWidgets,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        actionsWidget,
                      ],
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _DestinationOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _DestinationOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? colorScheme.primaryContainer.withValues(alpha: 0.55)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? colorScheme.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
