import 'dart:io';

import 'package:flutter/material.dart';

import '../models/aac_card_model.dart';
import '../services/card_package_service.dart';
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
  late final TextEditingController _folderNameController;
  late final List<AACCard> _availableFolders;

  @override
  void initState() {
    super.initState();
    _availableFolders = _collectFolders(widget.currentCards);
    final isSingleRootFolder = widget.preview.rootItemCount == 1 &&
        widget.preview.rootCards.first.isFolder;
    _destinationMode = isSingleRootFolder
        ? ImportDestinationMode.homeRoot
        : ImportDestinationMode.separateFolder;
    _selectedFolderId =
        _availableFolders.isNotEmpty ? _availableFolders.first.id : null;
    _duplicateCount = widget.preview.duplicateCount;
    _newCount = widget.preview.newCardCount;

    final defaultName = widget.preview.packageName
        .replaceAll(CardPackageService.fileExtension, '')
        .replaceAll('_', ' ');
    _folderNameController = TextEditingController(
      text: defaultName.isEmpty ? 'Imported Cards' : defaultName,
    );

    if (_destinationMode != ImportDestinationMode.homeRoot) {
      _recalculateDuplicates();
    }
  }

  @override
  void dispose() {
    _folderNameController.dispose();
    super.dispose();
  }

  List<AACCard> _collectFolders(List<AACCard> cards) {
    final result = <AACCard>[];
    void walk(AACCard c) {
      if (c.isFolder) {
        result.add(c);
        for (final sub in c.subCards) {
          walk(sub);
        }
      }
    }

    for (final c in cards) {
      walk(c);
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final p = widget.preview;
    final effectiveNew = _duplicatePolicy == DuplicatePolicy.importAsCopy
        ? p.rootItemCount
        : _newCount;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: StyledDialogHeader(
        icon: Icons.download_for_offline_rounded,
        title: 'Import Shared Cards',
        subtitle: p.packageName,
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p.totalCardCount} ${p.totalCardCount == 1 ? "card" : "cards"}'
                      '${p.totalFolderCount > 0 ? " • ${p.totalFolderCount} ${p.totalFolderCount == 1 ? "folder" : "folders"}" : ""}'
                      ' • ${p.mediaCount} media • ${_formatBytes(p.estimatedBytes)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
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
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Destination',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              RadioListTile<ImportDestinationMode>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Home'),
                subtitle: const Text('Add directly to your Home board'),
                value: ImportDestinationMode.homeRoot,
                groupValue: _destinationMode,
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _destinationMode = val);
                  _recalculateDuplicates();
                },
              ),
              if (_availableFolders.isNotEmpty)
                RadioListTile<ImportDestinationMode>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Existing Folder'),
                  subtitle: _destinationMode ==
                          ImportDestinationMode.existingFolder
                      ? DropdownButton<String>(
                          isExpanded: true,
                          value: _selectedFolderId,
                          items: _availableFolders
                              .map(
                                (f) => DropdownMenuItem<String>(
                                  value: f.id,
                                  child: Text(
                                    f.getLabel(widget.language),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (id) {
                            if (id == null) return;
                            setState(() => _selectedFolderId = id);
                            _recalculateDuplicates();
                          },
                        )
                      : const Text('Place inside a folder you already have'),
                  value: ImportDestinationMode.existingFolder,
                  groupValue: _destinationMode,
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _destinationMode = val);
                    _recalculateDuplicates();
                  },
                ),
              RadioListTile<ImportDestinationMode>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Separate Imported Folder'),
                subtitle: _destinationMode ==
                        ImportDestinationMode.separateFolder
                    ? Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: TextField(
                          controller: _folderNameController,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Folder name',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      )
                    : const Text('Group imported cards in a new folder'),
                value: ImportDestinationMode.separateFolder,
                groupValue: _destinationMode,
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _destinationMode = val);
                  _recalculateDuplicates();
                },
              ),
              if (_duplicateCount > 0) ...[
                const Divider(height: 16),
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
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Importing adds content to your board and never replaces existing cards or global settings.',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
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
                      separateFolderName: _folderNameController.text.trim(),
                      duplicatePolicy: _duplicatePolicy,
                    ),
                  ),
        ),
      ],
    );
  }
}
