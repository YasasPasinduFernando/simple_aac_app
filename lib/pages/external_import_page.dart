import 'dart:io';

import 'package:flutter/material.dart';

import '../models/aac_card_model.dart';
import '../services/backup_service.dart';
import '../services/card_package_service.dart';
import '../services/caregiver_lock_service.dart';
import '../services/external_import_service.dart';
import '../utils/external_import_strings.dart';
import '../widgets/dialog_scrollbar.dart';
import '../widgets/import_package_dialog.dart';

enum _ExternalImportStage {
  reading,
  caregiverLock,
  cardPreview,
  backupPreview,
  progress,
  success,
  error,
}

/// Caregiver-friendly native external file import and restore flow.
class ExternalImportPage extends StatefulWidget {
  final ExternalImportRequest request;
  final String language;
  final List<AACCard> currentCards;
  final Map<String, Set<String>> visibleCardIdsByParent;
  final Map<String, dynamic> Function() buildBackupSettings;
  final VoidCallback onCardsChanged;
  final Future<void> Function(BackupPayload payload) onApplyFullRestore;

  const ExternalImportPage({
    Key? key,
    required this.request,
    required this.language,
    required this.currentCards,
    required this.visibleCardIdsByParent,
    required this.buildBackupSettings,
    required this.onCardsChanged,
    required this.onApplyFullRestore,
  }) : super(key: key);

  @override
  State<ExternalImportPage> createState() => _ExternalImportPageState();
}

class _ExternalImportPageState extends State<ExternalImportPage> {
  final CardPackageCancellationToken _cancelToken = CardPackageCancellationToken();
  late _ExternalImportStage _stage;
  bool _caregiverUnlocked = false;
  bool _restoreConfirmed = false;
  bool _isBackupSuccess = false;
  int _importedCount = 0;
  String _errorCode = 'NOT_SIMPLE_AAC_FILE';
  String _progressTitle = '';
  List<String> _progressSteps = const [];
  ExternalImportInspection? _inspection;
  bool _cleanedUp = false;

  ExternalImportStrings get _s => ExternalImportStrings(widget.language);
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _caregiverUnlocked = !CaregiverLockService.instance.isEnabled;
    if (widget.request.errorCode != null) {
      _stage = _ExternalImportStage.error;
      _errorCode = widget.request.errorCode!;
    } else if (!_caregiverUnlocked) {
      _stage = _ExternalImportStage.caregiverLock;
    } else {
      _stage = _ExternalImportStage.reading;
      WidgetsBinding.instance.addPostFrameCallback((_) => _inspectFile());
    }
  }

  @override
  void dispose() {
    _cancelToken.cancel();
    _scrollController.dispose();
    _cleanupResources();
    super.dispose();
  }

  Future<void> _cleanupResources() async {
    if (_cleanedUp) return;
    _cleanedUp = true;
    await _inspection?.cardPreview?.disposeStaging();
    await ExternalImportService.cleanupStagedFile(widget.request.stagedPath);
    ExternalImportService.endOperation();
  }

  Future<void> _inspectFile() async {
    final path = widget.request.stagedPath;
    if (path == null || path.isEmpty) {
      if (!mounted) return;
      setState(() {
        _errorCode = 'FILE_UNAVAILABLE';
        _stage = _ExternalImportStage.error;
      });
      return;
    }

    setState(() => _stage = _ExternalImportStage.reading);

    final result = await ExternalImportService.inspectStagedFile(
      stagedFile: File(path),
      displayName: widget.request.displayName,
      currentCards: widget.currentCards,
      cancellationToken: _cancelToken,
    );

    if (!mounted || _cancelToken.isCancelled) return;

    _inspection = result;
    if (result.kind == ExternalArchiveKind.cardPackage && result.cardPreview != null) {
      setState(() => _stage = _ExternalImportStage.cardPreview);
    } else if (result.kind == ExternalArchiveKind.fullBackup &&
        result.backupPreview != null) {
      setState(() => _stage = _ExternalImportStage.backupPreview);
    } else {
      setState(() {
        _errorCode = result.errorCode ?? 'NOT_SIMPLE_AAC_FILE';
        _stage = _ExternalImportStage.error;
      });
    }
  }

  Future<void> _unlockCaregiver() async {
    final ok = await CaregiverLockService.instance.authenticate(
      context,
      title: _s.caregiverHeading,
      reason: _s.caregiverBody,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _errorCode = 'CAREGIVER_CANCELLED';
        _stage = _ExternalImportStage.error;
      });
      return;
    }
    _caregiverUnlocked = true;
    await _inspectFile();
  }

  Future<void> _startCardImport() async {
    final preview = _inspection?.cardPreview;
    if (preview == null) return;

    final decision = await ImportPackageDialog.show(
      context,
      preview: preview,
      currentCards: widget.currentCards,
      language: widget.language,
    );
    if (decision == null || !mounted) return;

    setState(() {
      _stage = _ExternalImportStage.progress;
      _progressTitle = _s.progressImportingCards;
      _progressSteps = [_s.stageValidated, _s.stageApplyingCards];
    });

    try {
      final result = await CardPackageService.commitStagedImport(
        preview: preview,
        activeCards: widget.currentCards,
        visibleCardIdsByParent: widget.visibleCardIdsByParent,
        destinationMode: decision.destinationMode,
        targetFolderId: decision.targetFolderId,
        separateFolderName: decision.separateFolderName,
        duplicatePolicy: decision.duplicatePolicy,
      );
      if (!mounted) return;
      widget.onCardsChanged();
      setState(() {
        _isBackupSuccess = false;
        _importedCount = result.importedTotalCardCount;
        _stage = _ExternalImportStage.success;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorCode = 'CORRUPTED_ARCHIVE';
        _stage = _ExternalImportStage.error;
      });
    }
  }

  Future<void> _startFullRestore() async {
    final path = widget.request.stagedPath;
    final info = _inspection?.backupPreview;
    if (path == null || path.isEmpty || info == null || !_restoreConfirmed) return;

    setState(() {
      _stage = _ExternalImportStage.progress;
      _progressTitle = _s.progressRestoringBackup;
      _progressSteps = [_s.stageValidated, _s.stageSafetySnapshot, _s.stageApplyingBackup];
    });

    final snapshotPath = await BackupService.createPreRestoreSafetySnapshot(
      widget.currentCards,
      settings: widget.buildBackupSettings(),
    );
    if (snapshotPath == null || !await File(snapshotPath).exists()) {
      if (!mounted) return;
      setState(() {
        _errorCode = 'SAFETY_SNAPSHOT_FAILED';
        _stage = _ExternalImportStage.error;
      });
      return;
    }

    try {
      final payload = await BackupService.restoreFromZipFile(File(path));
      if (payload.cards.isEmpty) {
        if (!mounted) return;
        setState(() {
          _errorCode = 'RESTORE_FAILED_PRESERVED';
          _stage = _ExternalImportStage.error;
        });
        return;
      }
      await widget.onApplyFullRestore(payload);
      if (!mounted) return;
      setState(() {
        _isBackupSuccess = true;
        _importedCount = info.totalCardCount;
        _stage = _ExternalImportStage.success;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorCode = 'RESTORE_FAILED_PRESERVED';
        _stage = _ExternalImportStage.error;
      });
    }
  }

  Future<void> _cancelAndClose() async {
    _cancelToken.cancel();
    await _cleanupResources();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String _appBarTitle() {
    switch (_stage) {
      case _ExternalImportStage.reading:
        return _s.appBarReading;
      case _ExternalImportStage.caregiverLock:
        return _s.appBarLock;
      case _ExternalImportStage.cardPreview:
        return _s.appBarCards;
      case _ExternalImportStage.backupPreview:
        return _s.appBarRestore;
      case _ExternalImportStage.progress:
        return _s.appBarProgress;
      case _ExternalImportStage.success:
        return _s.appBarSuccess;
      case _ExternalImportStage.error:
        return _s.appBarError;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final canPopNow = _stage != _ExternalImportStage.progress;

    return PopScope(
      canPop: canPopNow,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _cleanupResources();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_appBarTitle()),
          automaticallyImplyLeading: canPopNow,
          leading: canPopNow
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: _s.close,
                  onPressed: _cancelAndClose,
                )
              : null,
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return DialogScrollbar(
                controller: _scrollController,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 40)
                          .clamp(0.0, double.infinity),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: _buildStageBody(theme, cs),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStageBody(ThemeData theme, ColorScheme cs) {
    switch (_stage) {
      case _ExternalImportStage.reading:
        return _buildReading(theme, cs);
      case _ExternalImportStage.caregiverLock:
        return _buildCaregiverLock(theme, cs);
      case _ExternalImportStage.cardPreview:
        return _buildCardPreview(theme, cs);
      case _ExternalImportStage.backupPreview:
        return _buildBackupPreview(theme, cs);
      case _ExternalImportStage.progress:
        return _buildProgress(theme, cs);
      case _ExternalImportStage.success:
        return _buildSuccess(theme, cs);
      case _ExternalImportStage.error:
        return _buildError(theme, cs);
    }
  }

  Widget _buildHeaderIcon(IconData icon, Color bg, Color fg) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Icon(icon, size: 32, color: fg),
    );
  }

  Widget _buildReading(ThemeData theme, ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _buildHeaderIcon(
            Icons.description_rounded,
            cs.primaryContainer,
            cs.onPrimaryContainer,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _s.preparingHeading,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          widget.request.displayName,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_s.readingSubtitle, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
                const SizedBox(height: 14),
                _stepRow(Icons.check_circle_rounded, _s.fileReceivedStep, cs.primary),
                const SizedBox(height: 8),
                _stepRow(Icons.hourglass_top_rounded, _s.checkingContentsStep, cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: _cancelAndClose,
            child: Text(_s.cancel),
          ),
        ),
      ],
    );
  }

  Widget _buildCaregiverLock(ThemeData theme, ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _buildHeaderIcon(
            Icons.lock_outline_rounded,
            cs.primaryContainer,
            cs.onPrimaryContainer,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _s.caregiverHeading,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          _s.caregiverBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _unlockCaregiver,
            icon: const Icon(Icons.lock_open_rounded),
            label: Text(_s.unlockPreview),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: _cancelAndClose,
            child: Text(_s.cancel),
          ),
        ),
      ],
    );
  }

  Widget _buildCardPreview(ThemeData theme, ColorScheme cs) {
    final preview = _inspection!.cardPreview!;
    final successBg = theme.brightness == Brightness.dark
        ? const Color(0xFF143D2E)
        : const Color(0xFFE3F5EC);
    final successFg = theme.brightness == Brightness.dark
        ? const Color(0xFF8FE2BC)
        : const Color(0xFF17634C);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _buildHeaderIcon(Icons.description_rounded, successBg, successFg)),
        const SizedBox(height: 16),
        Text(
          _s.cardsReadyHeading,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          widget.request.displayName,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: successBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _s.validCardPackageBadge,
              style: theme.textTheme.labelMedium?.copyWith(
                color: successFg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _s.packageContentsTitle,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _metricTile(
                        theme,
                        cs,
                        Icons.grid_view_rounded,
                        '${preview.totalCardCount}',
                        _s.cardsLabel,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metricTile(
                        theme,
                        cs,
                        Icons.image_outlined,
                        '${preview.mediaCount}',
                        _s.imagesLabel,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _metricTile(
                        theme,
                        cs,
                        Icons.folder_outlined,
                        '${preview.totalFolderCount}',
                        _s.categoriesLabel,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metricTile(
                        theme,
                        cs,
                        Icons.sd_storage_outlined,
                        _formatBytes(widget.request.sizeBytes),
                        _s.sizeLabel,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.primaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_user_outlined, color: cs.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _s.existingCardsSafeTitle,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(_s.existingCardsSafeBody, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _startCardImport,
            icon: const Icon(Icons.download_rounded),
            label: Text(_s.importCardsButton),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: _cancelAndClose,
            child: Text(_s.cancel),
          ),
        ),
      ],
    );
  }

  Widget _buildBackupPreview(ThemeData theme, ColorScheme cs) {
    final info = _inspection!.backupPreview!;
    final created = _inspection!.backupCreatedAt;
    final successBg = theme.brightness == Brightness.dark
        ? const Color(0xFF143D2E)
        : const Color(0xFFE3F5EC);
    final successFg = theme.brightness == Brightness.dark
        ? const Color(0xFF8FE2BC)
        : const Color(0xFF17634C);
    final warnBg = theme.brightness == Brightness.dark
        ? const Color(0xFF3E2D12)
        : const Color(0xFFFFF4DE);
    final warnFg = theme.brightness == Brightness.dark
        ? const Color(0xFFFFCF81)
        : const Color(0xFF85560A);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _buildHeaderIcon(Icons.description_rounded, successBg, successFg)),
        const SizedBox(height: 16),
        Text(
          _s.backupReadyHeading,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          widget.request.displayName,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: successBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _s.validFullBackupBadge,
              style: theme.textTheme.labelMedium?.copyWith(
                color: successFg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (created != null) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_s.createdLabel, style: theme.textTheme.bodyMedium),
                      Text(
                        '${created.year}-${created.month.toString().padLeft(2, '0')}-${created.day.toString().padLeft(2, '0')}',
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_s.sizeLabel, style: theme.textTheme.bodyMedium),
                    Text(
                      _formatBytes(widget.request.sizeBytes),
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _metricTile(
                        theme,
                        cs,
                        Icons.grid_view_rounded,
                        '${info.totalCardCount}',
                        _s.cardsLabel,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metricTile(
                        theme,
                        cs,
                        Icons.folder_outlined,
                        '${info.folderCount}',
                        _s.categoriesLabel,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _metricTile(
                  theme,
                  cs,
                  Icons.perm_media_outlined,
                  '${info.mediaFileCount}',
                  '${_s.imagesLabel} / ${_s.recordingsLabel}',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: warnBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, color: warnFg, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _s.restoreWarningTitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: warnFg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(_s.restoreWarningBody, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          value: _restoreConfirmed,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(_s.restoreConfirmCheckbox, style: theme.textTheme.bodyMedium),
          onChanged: (v) => setState(() => _restoreConfirmed = v == true),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _restoreConfirmed ? _startFullRestore : null,
            icon: const Icon(Icons.restore_rounded),
            label: Text(_s.restoreBackupButton),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: _cancelAndClose,
            child: Text(_s.cancel),
          ),
        ),
      ],
    );
  }

  Widget _buildProgress(ThemeData theme, ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _buildHeaderIcon(
            Icons.download_for_offline_rounded,
            cs.primaryContainer,
            cs.onPrimaryContainer,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _progressTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          _s.keepAppOpen,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LinearProgressIndicator(),
                const SizedBox(height: 16),
                for (int i = 0; i < _progressSteps.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _stepRow(
                    i < _progressSteps.length - 1
                        ? Icons.check_circle_rounded
                        : Icons.hourglass_top_rounded,
                    _progressSteps[i],
                    i < _progressSteps.length - 1 ? cs.primary : cs.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccess(ThemeData theme, ColorScheme cs) {
    final successBg = theme.brightness == Brightness.dark
        ? const Color(0xFF143D2E)
        : const Color(0xFFE3F5EC);
    final successFg = theme.brightness == Brightness.dark
        ? const Color(0xFF8FE2BC)
        : const Color(0xFF17634C);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _buildHeaderIcon(Icons.check_rounded, successBg, successFg)),
        const SizedBox(height: 16),
        Text(
          _isBackupSuccess ? _s.successBackupHeading : _s.successCardsHeading,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          '$_importedCount ${_s.cardsLabel}',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        if (_isBackupSuccess) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, color: cs.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _s.successSafetyPreserved,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: _cancelAndClose,
            child: Text(_s.done),
          ),
        ),
      ],
    );
  }

  Widget _buildError(ThemeData theme, ColorScheme cs) {
    final copy = _s.errorCopy(_errorCode);
    final stagedValid = widget.request.stagedPath != null &&
        _errorCode == 'CORRUPTED_ARCHIVE' &&
        File(widget.request.stagedPath!).existsSync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _buildHeaderIcon(
            Icons.warning_amber_rounded,
            cs.errorContainer,
            cs.onErrorContainer,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          copy.heading,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          widget.request.displayName,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: cs.error, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(copy.body, style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (stagedValid) ...[
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _inspectFile,
              child: Text(_s.retry),
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          height: 50,
          child: stagedValid
              ? OutlinedButton(onPressed: _cancelAndClose, child: Text(_s.close))
              : FilledButton(onPressed: _cancelAndClose, child: Text(_s.close)),
        ),
      ],
    );
  }

  Widget _stepRow(IconData icon, String label, Color color) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(label)),
      ],
    );
  }

  Widget _metricTile(
    ThemeData theme,
    ColorScheme cs,
    IconData icon,
    String value,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '—';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
