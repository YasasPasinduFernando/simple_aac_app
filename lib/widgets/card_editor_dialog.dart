import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import '../models/aac_card_model.dart';
import '../models/tutorial_step.dart';
import '../services/app_localization_service.dart';
import '../services/card_editor_draft_service.dart';
import '../services/card_storage_service.dart';
import '../services/multilingual_concept_service.dart';
import '../services/network_policy_service.dart';
import '../services/tutorial_service.dart';
import '../utils/animated_media_helper.dart';
import '../utils/app_permissions_helper.dart';
import '../utils/camera_object_helper.dart';
import '../utils/card_image.dart';
import 'crop_zoom_dialog.dart';
import 'dialog_scrollbar.dart';
import 'smart_image_search_dialog.dart';
import 'styled_dialog_header.dart';
import 'tutorial/tutorial_overlay.dart';

enum CardEditorAction { saved, addSubCard, manageSubCards, duplicate, share }

enum _FolderToWordChoice { moveToHome, delete, cancel }

class CardEditorDialog extends StatefulWidget {
  final AACCard card;
  final bool isNew;
  final List<String> categories;
  final AudioPlayer audioPlayer;
  final VoidCallback? onPickImage;
  final CameraAnalysisResult? initialCameraAnalysis;
  final String language;
  final List<String> parentStackIds;
  final void Function(List<AACCard> movedCards)? onMoveSubCardsToHome;
  final ValueChanged<String>? onMediaCreated;
  final void Function(AACCard candidateCard)? onDuplicate;

  const CardEditorDialog({
    Key? key,
    required this.card,
    required this.isNew,
    required this.categories,
    required this.audioPlayer,
    this.onPickImage,
    this.initialCameraAnalysis,
    this.language = 'en',
    this.parentStackIds = const [],
    this.onMoveSubCardsToHome,
    this.onMediaCreated,
    this.onDuplicate,
  }) : super(key: key);

  @override
  State<CardEditorDialog> createState() => _CardEditorDialogState();
}

class _CardEditorDialogState extends State<CardEditorDialog> {
  final AudioRecorder _recorder = AudioRecorder();
  final ImagePicker _picker = ImagePicker();

  StreamSubscription<void>? _completeSub;

  late final TextEditingController _controllerEn;
  late final TextEditingController _controllerSi;
  late final TextEditingController _controllerTa;

  String _selectedCategory = 'General';
  String _selectedType = 'word';
  bool _isRecording = false;
  double _recordProgress = 0.0;
  Timer? _recordTimer;
  DateTime? _recordStart;
  bool _isPlaying = false;
  bool _isClosing = false;
  bool _isSaving = false;
  bool _isMediaBusy = false;
  String? _mediaStatusMessage;
  int _mediaOpId = 0;
  String _detectedConcept = '';
  CameraAnalysisResult? _cameraAnalysis;
  late final String? _initialImagePath;
  final List<String> _temporaryCroppedPaths = [];

  final GlobalKey _cardMediaKey = GlobalKey();
  final GlobalKey _cardLabelsKey = GlobalKey();
  final GlobalKey _cardVoiceKey = GlobalKey();
  final GlobalKey _cardSaveKey = GlobalKey();

  void Function(TutorialStepType)? _previousTutorialAction;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    TutorialService.instance.registerKey('card_editor_media_section', _cardMediaKey);
    TutorialService.instance.registerKey('card_editor_labels_section', _cardLabelsKey);
    TutorialService.instance.registerKey('card_editor_voice_section', _cardVoiceKey);
    TutorialService.instance.registerKey('card_editor_save_button', _cardSaveKey);

    _previousTutorialAction = TutorialService.instance.onActionRequested;
    TutorialService.instance.onActionRequested = (step) {
      if (!mounted) return;
      if (step == TutorialStepType.saveCard) {
        if (!_isClosing) {
          _isClosing = true;
          _stopAll().then((_) {
            if (mounted) _saveCard();
          });
        }
      }
    };

    _initialImagePath = widget.card.imagePath;
    _cameraAnalysis = widget.initialCameraAnalysis;
    _controllerEn = TextEditingController(text: widget.card.label);
    _controllerSi = TextEditingController(text: widget.card.labelSinhala ?? '');
    _controllerTa = TextEditingController(text: widget.card.labelTamil ?? '');
    _selectedCategory = widget.card.category;
    _selectedType = widget.card.type;

    _controllerEn.addListener(_updateConcept);
    _controllerSi.addListener(_updateConcept);
    _controllerTa.addListener(_updateConcept);
    _updateConcept();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      TutorialService.instance.notifyCardEditorOpened();
    });
  }

  void _updateConcept() {
    final primary = _controllerSi.text.trim().isNotEmpty
        ? _controllerSi.text.trim()
        : (_controllerTa.text.trim().isNotEmpty
            ? _controllerTa.text.trim()
            : _controllerEn.text.trim());
    var concept = MultilingualConceptService.normalizeConcept(primary);

    // If Sinhala/Tamil input was outside our offline glossary while English is filled,
    // use the normalized English label for fast accurate search.
    if (!MultilingualConceptService.isLatinScript(concept) &&
        _controllerEn.text.trim().isNotEmpty) {
      concept = MultilingualConceptService.normalizeConcept(_controllerEn.text);
    }

    if (concept != _detectedConcept) {
      setState(() {
        _detectedConcept = concept;
      });
    }
  }

  @override
  void dispose() {
    TutorialService.instance.onActionRequested = _previousTutorialAction;
    _recordTimer?.cancel();
    _completeSub?.cancel();
    _recorder.dispose();
    _controllerEn.dispose();
    _controllerSi.dispose();
    _controllerTa.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _safeIdForFile(String raw) {
    return raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }

  void _revertUnsavedImage() {
    widget.card.imagePath = _initialImagePath;
    for (final path in _temporaryCroppedPaths) {
      if (path != _initialImagePath) {
        try {
          PaintingBinding.instance.imageCache.evict(FileImage(File(path)));
          final f = File(path);
          if (f.existsSync()) {
            f.deleteSync();
          }
        } catch (_) {}
      }
    }
    _temporaryCroppedPaths.clear();
  }

  void _resetMediaBusy(int opId) {
    if (opId != _mediaOpId) return;
    if (mounted) {
      setState(() {
        _isMediaBusy = false;
        _mediaStatusMessage = null;
      });
    } else {
      _isMediaBusy = false;
      _mediaStatusMessage = null;
    }
  }

  Future<void> _adjustCurrentImage() async {
    final currentPath = widget.card.imagePath;
    if (currentPath == null || currentPath.isEmpty || isGifImagePath(currentPath)) return;
    if (_isMediaBusy || _isClosing || _isSaving) return;
    final opId = ++_mediaOpId;
    setState(() {
      _isMediaBusy = true;
      _mediaStatusMessage = AppStrings.current.t('media.status.processingPhoto');
    });
    try {
      final cropped = await CropZoomDialog.show(context, imagePath: currentPath);
      if (cropped != null && mounted && opId == _mediaOpId) {
        _temporaryCroppedPaths.add(cropped);
        setState(() {
          widget.card.imagePath = cropped;
        });
      }
    } finally {
      _resetMediaBusy(opId);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isMediaBusy || _isClosing || _isSaving) return;
    final opId = ++_mediaOpId;
    final s = AppStrings.current;
    setState(() {
      _isMediaBusy = true;
      _mediaStatusMessage = s.t('media.status.processingPhoto');
    });
    try {
      final allowed = await AppPermissionsHelper.ensureLegacyStorageIfNeeded(context);
      if (!allowed || !mounted || opId != _mediaOpId) return;

      await CardEditorDraftService.saveDraft(
        card: widget.card,
        isNew: widget.isNew,
        parentStackIds: widget.parentStackIds,
        label: _controllerEn.text,
        labelSinhala: _controllerSi.text,
        labelTamil: _controllerTa.text,
        category: _selectedCategory,
      );

      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null || !mounted || opId != _mediaOpId) return;

      String finalPath = picked.path;
      if (!isGifImagePath(picked.path)) {
        _temporaryCroppedPaths.add(picked.path);
        final cropped = await CropZoomDialog.show(context, imagePath: picked.path);
        if (cropped == null || !mounted || opId != _mediaOpId) {
          _temporaryCroppedPaths.remove(picked.path);
          return;
        }
        _temporaryCroppedPaths.add(cropped);
        finalPath = cropped;
      }

      setState(() {
        widget.card.imagePath = finalPath;
        _cameraAnalysis = null;
      });
      TutorialService.instance.notifyMediaSelected();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('cardEditor.galleryUnavailable')),
        ),
      );
    } finally {
      await CardEditorDraftService.clearDraft();
      _resetMediaBusy(opId);
    }
  }

  Future<void> _pickFromCamera() async {
    if (_isMediaBusy || _isClosing || _isSaving) return;
    final opId = ++_mediaOpId;
    final s = AppStrings.current;
    setState(() {
      _isMediaBusy = true;
      _mediaStatusMessage = s.t('media.status.processingPhoto');
    });
    try {
      await CardEditorDraftService.saveDraft(
        card: widget.card,
        isNew: widget.isNew,
        parentStackIds: widget.parentStackIds,
        label: _controllerEn.text,
        labelSinhala: _controllerSi.text,
        labelTamil: _controllerTa.text,
        category: _selectedCategory,
      );

      final outcome = await CameraObjectHelper.captureAndVerify(
        context,
        cardId: widget.card.id,
        imageQuality: 85,
      );
      if (outcome == null || !mounted || opId != _mediaOpId) return;

      String finalPath = outcome.imagePath;
      if (!isGifImagePath(outcome.imagePath)) {
        _temporaryCroppedPaths.add(outcome.imagePath);
        final cropped = await CropZoomDialog.show(context, imagePath: outcome.imagePath);
        if (cropped == null || !mounted || opId != _mediaOpId) {
          try {
            PaintingBinding.instance.imageCache.evict(FileImage(File(outcome.imagePath)));
            final f = File(outcome.imagePath);
            if (f.existsSync()) f.deleteSync();
          } catch (_) {}
          _temporaryCroppedPaths.remove(outcome.imagePath);
          return;
        }
        _temporaryCroppedPaths.add(cropped);
        finalPath = cropped;
      }

      setState(() {
        widget.card.imagePath = finalPath;
        _cameraAnalysis = outcome.analysis;
      });
      TutorialService.instance.notifyMediaSelected();
    } catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          title: StyledDialogHeader(
            icon: Icons.camera_alt_rounded,
            title: s.t('cardEditor.cameraUnavailable'),
            subtitle: s.t('cardEditor.cameraUnavailableSub'),
            accentColor: Theme.of(ctx).colorScheme.error,
          ),
          content: Text(
            '${s.t('cardEditor.cameraPermissionMsg')} ($e)',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('common.close')),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.settings_rounded, size: 18),
              label: Text(s.t('cardEditor.openSettings')),
              onPressed: () {
                Navigator.pop(ctx);
                AppPermissionsHelper.openSettings();
              },
            ),
          ],
        ),
      );
    } finally {
      await CardEditorDraftService.clearDraft();
      _resetMediaBusy(opId);
    }
  }

  Future<void> _pickAnimatedClip() async {
    if (_isMediaBusy || _isClosing || _isSaving) return;
    final opId = ++_mediaOpId;
    final s = AppStrings.current;
    setState(() {
      _isMediaBusy = true;
      _mediaStatusMessage = s.t('media.status.loadingPreview');
    });
    try {
      final savedPath = await AnimatedMediaHelper.pickOrCreateAnimatedGif(
        context,
        cardId: widget.card.id,
        onStatusChanged: (status) {
          if (!mounted || opId != _mediaOpId) return;
          setState(() {
            _mediaStatusMessage = status ?? s.t('media.status.loadingPreview');
          });
        },
      );
      if (savedPath == null || !mounted || opId != _mediaOpId) return;
      setState(() {
        widget.card.imagePath = savedPath;
        _cameraAnalysis = null;
      });
      TutorialService.instance.notifyMediaSelected();
    } finally {
      _resetMediaBusy(opId);
    }
  }

  Future<void> _openSmartSearch() async {
    if (_isMediaBusy || _isClosing || _isSaving) return;
    final opId = ++_mediaOpId;
    setState(() {
      _isMediaBusy = true;
      _mediaStatusMessage = AppStrings.current.t('media.status.loadingPreview');
    });
    try {
      final query = _detectedConcept.isNotEmpty
          ? _detectedConcept
          : (_controllerEn.text.trim().isNotEmpty
              ? _controllerEn.text.trim()
              : '');

      final resultPath = await showDialog<String>(
        context: context,
        builder: (context) => SmartImageSearchDialog(
          initialQuery: query,
          cardId: widget.card.id,
          language: widget.language,
        ),
      );

      if (resultPath != null && mounted && opId == _mediaOpId) {
        setState(() {
          widget.card.imagePath = resultPath;
          _cameraAnalysis = null;
        });
        TutorialService.instance.notifyMediaSelected();
      }
    } finally {
      _resetMediaBusy(opId);
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    _recordTimer?.cancel();
    _recordTimer = null;
    try {
      final path = await _recorder.stop();
      if (path != null) {
        widget.card.voicePath = path;
        widget.onMediaCreated?.call(path);
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _recordProgress = 0.0;
    });
  }

  Future<void> _startRecording() async {
    if (_isRecording) return;
    final allowed = await AppPermissionsHelper.ensureMicrophonePermission(context);
    if (!allowed) return;
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.current.t('toast.micPermission'))),
        );
      }
      return;
    }

    final dir = await CardStorageService.mediaDirectory('voices');
    final safeId = _safeIdForFile(widget.card.id);
    final path = '${dir.path}/voice_${safeId}_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(const RecordConfig(), path: path);
    _recordStart = DateTime.now();
    setState(() {
      _isRecording = true;
      _recordProgress = 0.0;
    });

    _recordTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (_recordStart == null) return;
      final elapsedMs = DateTime.now().difference(_recordStart!).inMilliseconds;
      final progress = (elapsedMs / 15000).clamp(0.0, 1.0);
      if (!mounted) return;
      setState(() {
        _recordProgress = progress;
      });
      if (elapsedMs >= 15000) {
        _stopRecording();
      }
    });
  }

  void _disposePlayback() {
    _completeSub?.cancel();
    _completeSub = null;
  }

  Future<void> _stopPlayback() async {
    if (!_isPlaying) return;
    await widget.audioPlayer.stop();
    if (!mounted) return;
    setState(() {
      _isPlaying = false;
    });
  }

  Future<void> _startPlayback() async {
    if (_isRecording) {
      await _stopRecording();
    }
    if (widget.card.voicePath == null) return;
    if (!await File(widget.card.voicePath!).exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.current.t('toast.recordedNotFound'))),
        );
      }
      return;
    }
    _disposePlayback();

    _completeSub = widget.audioPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
      });
      _disposePlayback();
    });

    try {
      await widget.audioPlayer.play(DeviceFileSource(widget.card.voicePath!));
      if (!mounted) return;
      setState(() {
        _isPlaying = true;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.current.t('toast.recordedPlayFailed'))),
        );
      }
    }
  }

  Future<void> _stopAll() async {
    if (_isRecording) {
      await _stopRecording();
    }
    await _stopPlayback();
    _disposePlayback();
  }

  void _saveCardFormToCard() {
    widget.card.label = _controllerEn.text.trim();
    widget.card.labelSinhala = _controllerSi.text.trim().isEmpty ? null : _controllerSi.text.trim();
    widget.card.labelTamil = _controllerTa.text.trim().isEmpty ? null : _controllerTa.text.trim();
    widget.card.category = _selectedCategory;
    widget.card.type = _selectedType;
  }

  int _countAllDescendants(AACCard c) {
    int count = 0;
    for (final child in c.subCards) {
      count += 1 + _countAllDescendants(child);
    }
    return count;
  }

  Future<_FolderToWordChoice?> _showFolderToWordSafeguardDialog() async {
    final subCardsCount = widget.card.subCards.length;
    int totalDescendants = 0;
    for (final child in widget.card.subCards) {
      totalDescendants += 1 + _countAllDescendants(child);
    }

    return showDialog<_FolderToWordChoice>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const StyledDialogHeader(
          icon: Icons.warning_amber_rounded,
          title: 'Convert Folder to Word Card?',
          accentColor: Color(0xFFF59E0B),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This folder currently contains $subCardsCount sub-card(s)'
              '${totalDescendants > subCardsCount ? " ($totalDescendants total including nested cards)" : ""}.\n\n'
              'Word cards cannot hold sub-cards. Please choose what to do with the existing sub-cards:',
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (int i = 0;
                    i <
                        (widget.card.subCards.length > 5
                            ? 5
                            : widget.card.subCards.length);
                    i++)
                  Chip(
                    avatar: Icon(
                      widget.card.subCards[i].type == 'folder'
                          ? Icons.folder_rounded
                          : Icons.chat_bubble_outline_rounded,
                      size: 16,
                      color: Color(widget.card.subCards[i].colorValue),
                    ),
                    label: Text(
                      widget.card.subCards[i].getLabel(widget.language),
                      style: const TextStyle(fontSize: 12),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                if (widget.card.subCards.length > 5)
                  Chip(
                    label: Text('+${widget.card.subCards.length - 5} more'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                key: const ValueKey('folder_to_word_move_home'),
                icon: const Icon(Icons.home_rounded, size: 18),
                label: const Text(
                  'Move to Home Board (Recommended)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () =>
                    Navigator.pop(ctx, _FolderToWordChoice.moveToHome),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('folder_to_word_delete'),
                icon: const Icon(Icons.delete_forever_rounded,
                    size: 18, color: Colors.red),
                label: const Text(
                  'Delete Sub-Cards',
                  style:
                      TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.redAccent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  final reallyDelete = await showDialog<bool>(
                    context: ctx,
                    builder: (innerCtx) => AlertDialog(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      title: const StyledDialogHeader(
                        icon: Icons.delete_forever_rounded,
                        title: 'Confirm Delete Sub-Cards',
                        accentColor: Colors.red,
                      ),
                      content: Text(
                        'Are you sure you want to permanently delete $totalDescendants card(s) '
                        '(all sub-cards and nested descendants)?\n\n'
                        'This action cannot be undone except via Undo.',
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(innerCtx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(innerCtx, true),
                          child: Text('Delete ($totalDescendants cards)'),
                        ),
                      ],
                    ),
                  );
                  if (reallyDelete == true) {
                    if (ctx.mounted) {
                      Navigator.pop(ctx, _FolderToWordChoice.delete);
                    }
                  }
                },
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.center,
                child: TextButton(
                  key: const ValueKey('folder_to_word_cancel'),
                  onPressed: () =>
                      Navigator.pop(ctx, _FolderToWordChoice.cancel),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  AACCard _buildCandidateDuplicateCard() {
    final enLabel = _controllerEn.text.trim().isNotEmpty
        ? _controllerEn.text.trim()
        : widget.card.label;
    final siLabel = _controllerSi.text.trim().isNotEmpty
        ? _controllerSi.text.trim()
        : widget.card.labelSinhala;
    final taLabel = _controllerTa.text.trim().isNotEmpty
        ? _controllerTa.text.trim()
        : widget.card.labelTamil;

    return AACCard(
      id: '',
      label: enLabel,
      labelSinhala: siLabel,
      labelTamil: taLabel,
      category: _selectedCategory,
      type: 'word',
      colorValue: widget.card.colorValue,
      imagePath: widget.card.imagePath,
      voicePath: widget.card.voicePath,
      subCards: const [],
    );
  }

  Future<void> _handleDuplicatePressed() async {
    if (_isClosing) return;

    final candidate = _buildCandidateDuplicateCard();

    final confirmed =
        await _showDuplicateConfirmationDialog(context, candidate);
    if (confirmed == true && mounted) {
      _isClosing = true;
      await _stopAll();
      if (widget.onDuplicate != null) {
        widget.onDuplicate!(candidate);
      }
      if (mounted) {
        Navigator.pop(context, CardEditorAction.duplicate);
      }
    }
  }

  bool _hasUnsavedEdits() {
    if (_controllerEn.text.trim() != widget.card.label.trim()) return true;
    if (_controllerSi.text.trim() != (widget.card.labelSinhala ?? '').trim()) {
      return true;
    }
    if (_controllerTa.text.trim() != (widget.card.labelTamil ?? '').trim()) {
      return true;
    }
    if (_selectedCategory != widget.card.category) return true;
    if (_selectedType != widget.card.type) return true;
    if (widget.card.imagePath != _initialImagePath) return true;
    return false;
  }

  Future<void> _handleSharePressed() async {
    if (_isClosing || widget.isNew) return;
    if (_hasUnsavedEdits()) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Unsaved Edits'),
          content: const Text(
            'Unsaved changes will not be included in the shared package. Share the last saved version?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Share Saved'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
      _revertUnsavedImage();
    }
    _isClosing = true;
    await _stopAll();
    if (mounted) {
      Navigator.pop(context, CardEditorAction.share);
    }
  }

  Future<bool?> _showDuplicateConfirmationDialog(
    BuildContext context,
    AACCard candidate,
  ) {
    final targetLabel = candidate.getLabel(widget.language).isNotEmpty
        ? candidate.getLabel(widget.language)
        : candidate.label;

    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        contentPadding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.copy_rounded,
                    color: Color(0xFF0284C7),
                    size: 28,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppStrings.current.t('duplicate.title'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                AppStrings.current.t('duplicate.subtitle', {'name': targetLabel}),
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildConfirmationCardThumbnail(
                      card: widget.card,
                      label: widget.card.getLabel(widget.language),
                      isDuplicate: false,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: Color(0xFF0284C7),
                        size: 24,
                      ),
                    ),
                    _buildConfirmationCardThumbnail(
                      card: candidate,
                      label: targetLabel,
                      isDuplicate: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF0369A1),
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppStrings.current.t('duplicate.originalUnchanged'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppStrings.current.t('duplicate.addedBeside'),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('duplicate_card_cancel_btn'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(
                        AppStrings.current.t('common.cancel'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('duplicate_card_confirm_btn'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(
                        AppStrings.current.t('duplicate.actionBtn'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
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
  }

  Widget _buildConfirmationCardThumbnail({
    required AACCard card,
    required String label,
    required bool isDuplicate,
  }) {
    final hasImg = card.imagePath != null && card.imagePath!.isNotEmpty;
    final cardColor = Color(card.colorValue);

    final thumbnail = Container(
      width: 82,
      height: 86,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(6.0),
              child: hasImg
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: buildCardImage(
                        card.imagePath!,
                        fit: BoxFit.contain,
                      ),
                    )
                  : const Icon(
                      Icons.image_outlined,
                      color: Colors.black45,
                      size: 32,
                    ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            width: double.infinity,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );

    if (!isDuplicate) return thumbnail;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        thumbnail,
        Positioned(
          top: -6,
          right: -6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF0369A1),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Text(
              AppStrings.current.t('duplicate.newCopyBadge'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _saveCard() async {
    // Persist any active temporary cropped image to permanent app media
    if (widget.card.imagePath != null &&
        _temporaryCroppedPaths.contains(widget.card.imagePath)) {
      final permanentPath = await CardStorageService.persistMediaFile(
        widget.card.imagePath!,
        cardId: widget.card.id,
        mediaType: 'images',
      );
      widget.onMediaCreated?.call(permanentPath);
      widget.card.imagePath = permanentPath;
    }
    for (final path in _temporaryCroppedPaths) {
      if (path != widget.card.imagePath && path != _initialImagePath) {
        try {
          PaintingBinding.instance.imageCache.evict(FileImage(File(path)));
          final f = File(path);
          if (f.existsSync()) {
            f.deleteSync();
          }
        } catch (_) {}
      }
    }
    _temporaryCroppedPaths.clear();

    if (widget.card.subCards.isNotEmpty && _selectedType == 'word') {
      final choice = await _showFolderToWordSafeguardDialog();
      if (choice == _FolderToWordChoice.cancel || choice == null) {
        setState(() {
          _selectedType = 'folder';
          _isSaving = false;
        });
        return;
      }
      if (choice == _FolderToWordChoice.moveToHome) {
        final subCardsToMove = List<AACCard>.from(widget.card.subCards);
        widget.card.subCards.clear();
        _saveCardFormToCard();
        widget.card.type = 'word';
        widget.onMoveSubCardsToHome?.call(subCardsToMove);
        TutorialService.instance.notifyCardSaved(widget.card.id);
        if (mounted) {
          _isClosing = true;
          Navigator.pop(context, CardEditorAction.saved);
        }
        return;
      }
      if (choice == _FolderToWordChoice.delete) {
        widget.card.subCards.clear();
        _saveCardFormToCard();
        widget.card.type = 'word';
        TutorialService.instance.notifyCardSaved(widget.card.id);
        if (mounted) {
          _isClosing = true;
          Navigator.pop(context, CardEditorAction.saved);
        }
        return;
      }
    }

    _saveCardFormToCard();
    if (widget.card.type == 'word') {
      widget.card.subCards.clear();
    }
    TutorialService.instance.notifyCardSaved(widget.card.id);
    if (mounted) {
      _isClosing = true;
      Navigator.pop(context, CardEditorAction.saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final isLandscape = media.width > media.height;
    final maxWidth =
        (isLandscape ? media.width * 0.72 : media.width - 32).clamp(280.0, 520.0);
    final availableHeight = (media.height - viewInsetsBottom).clamp(140.0, media.height);
    final maxHeight =
        (availableHeight * (isLandscape ? 0.68 : 0.72)).clamp(100.0, 660.0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _isSaving || _isClosing) return;
        _isClosing = true;
        await _stopAll();
        _revertUnsavedImage();
        if (context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            title: StyledDialogHeader(
          icon: widget.isNew
              ? Icons.add_photo_alternate_rounded
              : Icons.edit_rounded,
          title: widget.isNew
              ? AppStrings.current.t('card.createNew.title')
              : AppStrings.current.t('card.edit.title'),
          trailing: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: (_isSaving || _isClosing)
                ? null
                : () async {
                    if (_isClosing || _isSaving) return;
                    _isClosing = true;
                    await _stopAll();
                    _revertUnsavedImage();
                    if (mounted) {
                      Navigator.pop(context);
                    }
                  },
          ),
        ),
        content: SizedBox(
          width: maxWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: DialogScrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                controller: _scrollController,
                child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildImageSection(context),
                  const SizedBox(height: 18),
                  _buildLabelSection(context),
                  const SizedBox(height: 18),
                  _buildAudioSection(context),
                  const SizedBox(height: 18),
                  _buildPropertiesSection(context),
                  if (!widget.isNew &&
                      (widget.card.type == 'folder' ||
                          widget.card.subCards.isNotEmpty ||
                          _selectedType == 'folder')) ...[
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 360;
                        final manageBtn = OutlinedButton.icon(
                          key: const ValueKey('card_editor_manage_subcards_btn'),
                          icon: const Icon(Icons.folder_copy_outlined, size: 18),
                          label: Text(
                            'Manage Sub-Cards (${widget.card.subCards.length})',
                            style: const TextStyle(fontSize: 13),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            if (_isClosing) return;
                            _isClosing = true;
                            await _stopAll();
                            if (mounted) {
                              _saveCardFormToCard();
                              Navigator.pop(context, CardEditorAction.manageSubCards);
                            }
                          },
                        );

                        final addSubBtn = OutlinedButton.icon(
                          key: const ValueKey('card_editor_add_subcard_btn'),
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                          label: const Text(
                            '+ Add Sub-Card',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            if (_isClosing) return;
                            _isClosing = true;
                            await _stopAll();
                            if (mounted) {
                              _saveCardFormToCard();
                              Navigator.pop(context, CardEditorAction.addSubCard);
                            }
                          },
                        );

                        if (isNarrow) {
                          return Column(
                            children: [
                              manageBtn,
                              const SizedBox(height: 8),
                              addSubBtn,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: manageBtn),
                            const SizedBox(width: 8),
                            Expanded(child: addSubBtn),
                          ],
                        );
                      },
                    ),
                  ],
                  if (!widget.isNew &&
                      widget.card.type == 'word' &&
                      widget.card.subCards.isEmpty &&
                      _selectedType == 'word') ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      key: const ValueKey('card_editor_duplicate_btn'),
                      icon: const Icon(Icons.copy_rounded, size: 20),
                      label: Text(
                        AppStrings.current.t('duplicate.btn'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0284C7),
                        side: const BorderSide(
                          color: Color(0xFF0284C7),
                          width: 1.5,
                        ),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _handleDuplicatePressed,
                    ),
                  ],
                  if (!widget.isNew) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: const ValueKey('card_editor_share_btn'),
                      icon: const Icon(Icons.ios_share_rounded, size: 20),
                      label: Text(
                        (widget.card.isFolder || _selectedType == 'folder')
                            ? AppStrings.current.t('sharePkg.shareFolder')
                            : AppStrings.current.t('sharePkg.shareCard'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0369A1),
                        side: const BorderSide(
                          color: Color(0xFF0369A1),
                          width: 1.5,
                        ),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _handleSharePressed,
                    ),
                  ],
                ],
              ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: (_isSaving || _isClosing)
                ? null
                : () async {
                    if (_isClosing || _isSaving) return;
                    _isClosing = true;
                    await _stopAll();
                    _revertUnsavedImage();
                    if (mounted) {
                      Navigator.pop(context);
                    }
                  },
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: _cardSaveKey,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: (_isMediaBusy || _isSaving || _isClosing)
                ? null
                : () async {
                    if (_isClosing || _isSaving || _isMediaBusy) return;
                    setState(() {
                      _isSaving = true;
                    });
                    await _stopAll();
                    if (!mounted) return;
                    await _saveCard();
                  },
            child: Text(
              AppStrings.current.t('card.save.title'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      TutorialOverlay(language: AppLocalization.appLanguage, isDialog: true),
    ],
  ),
);
  }

  Widget _buildImageSection(BuildContext context) {
    final imagePath = widget.card.imagePath;
    final hasImage = imagePath != null && imagePath.isNotEmpty;
    final isOnline = NetworkPolicyService.instance.isOnlineEnabled;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 140,
            width: double.infinity,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: _isMediaBusy
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.hourglass_top_rounded,
                          size: 28,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _mediaStatusMessage ??
                              AppStrings.current.t('media.status.processingPhoto'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                : hasImage
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildImageView(imagePath),
                      if (isGifImagePath(imagePath))
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.68),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'GIF',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                      if (!isGifImagePath(imagePath))
                        Positioned(
                          top: 8,
                          right: 44,
                          child: Material(
                            color: Colors.black.withValues(alpha: 0.6),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: _adjustCurrentImage,
                              child: Tooltip(
                                message: AppStrings.current.t('crop.title'),
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.crop_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              setState(() {
                                widget.card.imagePath = null;
                                _cameraAnalysis = null;
                              });
                            },
                            child: const Tooltip(
                              message: 'Remove Image',
                              child: Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.image_outlined,
                          size: 38,
                          color: colorScheme.outline,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'No Image Selected',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 10),
          if (hasImage && _cameraAnalysis != null) ...[
            _buildCameraDetectionBanner(context, _cameraAnalysis!),
            const SizedBox(height: 10),
          ],
          if (_detectedConcept.isNotEmpty) ...[
            InkWell(
              onTap: _openSmartSearch,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: isOnline
                      ? colorScheme.primaryContainer.withValues(alpha: 0.45)
                      : colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isOnline
                        ? colorScheme.primary.withValues(alpha: 0.25)
                        : colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    SmartSearchIcon(
                      size: 16,
                      color: isOnline ? colorScheme.primary : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppStrings.current.t(
                          'cardEditor.conceptLabel',
                          {'concept': _detectedConcept},
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isOnline
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isOnline
                          ? AppStrings.current.t('common.search')
                          : AppStrings.current.t('common.off'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isOnline
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Container(
            key: TutorialService.instance.getKey('card_editor_media_section'),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                width: 1.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _MediaSourceTile(
                          iconWidget: SmartSearchIcon(
                            size: 22,
                            color: isOnline ? colorScheme.primary : colorScheme.outline,
                          ),
                          label: isOnline
                              ? AppStrings.current.t('cardEditor.smartSearch')
                              : AppStrings.current.t('cardEditor.webOffline'),
                          accentColor: isOnline ? colorScheme.primary : colorScheme.outline,
                          isMuted: !isOnline,
                          onTap: _openSmartSearch,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MediaSourceTile(
                          icon: Icons.photo_library_rounded,
                          label: AppStrings.current.t('cardEditor.gallery'),
                          accentColor: colorScheme.secondary,
                          onTap: _pickFromGallery,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MediaSourceTile(
                          icon: Icons.camera_alt_rounded,
                          label: AppStrings.current.t('cardEditor.camera'),
                          accentColor: colorScheme.tertiary,
                          onTap: _pickFromCamera,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Material(
                  color: colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickAnimatedClip,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.gif_box_rounded,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppStrings.current.t('cardEditor.gifShortVideo'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ],
        ),
      );
  }

  Widget _buildCameraDetectionBanner(
    BuildContext context,
    CameraAnalysisResult analysis,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    if (!analysis.analyzerAvailable) return const SizedBox.shrink();

    if (!analysis.hasObject) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colorScheme.error.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: 18,
              color: colorScheme.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'No object detected in photo',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onErrorContainer,
                ),
              ),
            ),
            TextButton(
              onPressed: _pickFromCamera,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: const Text('Retake'),
            ),
          ],
        ),
      );
    }

    if (analysis.labels.isEmpty) return const SizedBox.shrink();

    final currentEn = _controllerEn.text.trim().toLowerCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.secondary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.center_focus_strong_rounded,
                size: 16,
                color: colorScheme.secondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Detected (offline) — tap to use word:',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: analysis.labels.map((label) {
              final isSelected = currentEn == label.toLowerCase();
              return ActionChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: Icon(
                  isSelected ? Icons.check_rounded : Icons.add_rounded,
                  size: 15,
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.onSecondaryContainer,
                ),
                label: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                onPressed: () => _applyRecognizedLabel(label),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Future<void> _applyRecognizedLabel(String label) async {
    final translation = MultilingualConceptService.lookupTranslations(label);
    final targetEn = translation?.english ?? label;
    final targetSi = translation?.sinhala;
    final targetTa = translation?.tamil;

    final currentEn = _controllerEn.text.trim();
    final currentSi = _controllerSi.text.trim();
    final currentTa = _controllerTa.text.trim();

    // Check if non-empty fields would be overwritten by different text
    final hasConflictingEn = currentEn.isNotEmpty &&
        currentEn.toLowerCase() != targetEn.toLowerCase();
    final hasConflictingSi = targetSi != null &&
        currentSi.isNotEmpty &&
        currentSi != targetSi;
    final hasConflictingTa = targetTa != null &&
        currentTa.isNotEmpty &&
        currentTa != targetTa;

    final Set<String> languagesToUpdate;

    if (hasConflictingEn || hasConflictingSi || hasConflictingTa) {
      final selected = await _showOverwriteConfirmationDialog(
        targetEn: targetEn,
        targetSi: targetSi,
        targetTa: targetTa,
      );
      if (selected == null || selected.isEmpty || !mounted) {
        return;
      }
      languagesToUpdate = selected;
    } else {
      languagesToUpdate = const {'en', 'si', 'ta'};
    }

    if (!mounted) return;

    setState(() {
      if (languagesToUpdate.contains('en')) {
        _controllerEn.text = targetEn;
        _controllerEn.selection = TextSelection.fromPosition(
          TextPosition(offset: targetEn.length),
        );
      }

      if (languagesToUpdate.contains('si') && targetSi != null) {
        _controllerSi.text = targetSi;
        _controllerSi.selection = TextSelection.fromPosition(
          TextPosition(offset: targetSi.length),
        );
      }

      if (languagesToUpdate.contains('ta') && targetTa != null) {
        _controllerTa.text = targetTa;
        _controllerTa.selection = TextSelection.fromPosition(
          TextPosition(offset: targetTa.length),
        );
      }
    });

    final updatedCount = languagesToUpdate.length;
    final hasTrilingual = targetSi != null && targetTa != null && updatedCount == 3;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasTrilingual
              ? AppStrings.current.t('toast.autoFilledTrilingual')
              : (updatedCount == 1 && languagesToUpdate.contains('en') && targetSi == null
                  ? AppStrings.current.t('toast.setEnglishLabel', {'label': targetEn})
                  : AppStrings.current.t('toast.updatedLabelsCount', {'count': '$updatedCount'})),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<Set<String>?> _showOverwriteConfirmationDialog({
    required String targetEn,
    required String? targetSi,
    required String? targetTa,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentEn = _controllerEn.text.trim();
    final currentSi = _controllerSi.text.trim();
    final currentTa = _controllerTa.text.trim();

    final repSi = (targetSi != null && targetSi.isNotEmpty) ? targetSi : '(unavailable)';
    final repTa = (targetTa != null && targetTa.isNotEmpty) ? targetTa : '(unavailable)';

    return showDialog<Set<String>>(
      context: context,
      builder: (ctx) {
        final selectedLanguages = <String>{'en', 'si', 'ta'};

        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final allSelected = selectedLanguages.length == 3;
            final selectedCount = selectedLanguages.length;

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              titlePadding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
              contentPadding: const EdgeInsets.symmetric(horizontal: 18),
              actionsPadding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              actionsOverflowButtonSpacing: 8,
              actionsOverflowDirection: VerticalDirection.down,
              title: StyledDialogHeader(
                icon: Icons.translate_rounded,
                title: 'Update card labels',
                subtitle: 'Choose which labels to replace',
                accentColor: colorScheme.primary,
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            selectedCount == 3
                                ? 'All 3 selected'
                                : '$selectedCount of 3 selected',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              setDialogState(() {
                                if (allSelected) {
                                  selectedLanguages.clear();
                                } else {
                                  selectedLanguages.addAll(['en', 'si', 'ta']);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: Checkbox(
                                      value: allSelected
                                          ? true
                                          : (selectedCount > 0 ? null : false),
                                      tristate: true,
                                      onChanged: (val) {
                                        setDialogState(() {
                                          if (val == true || !allSelected) {
                                            selectedLanguages.addAll(['en', 'si', 'ta']);
                                          } else {
                                            selectedLanguages.clear();
                                          }
                                        });
                                      },
                                      activeColor: colorScheme.primary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Select all',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildLanguageSelectionCard(
                      langCode: 'en',
                      langName: 'English',
                      current: currentEn,
                      replacement: targetEn,
                      isSelected: selectedLanguages.contains('en'),
                      onToggle: (checked) {
                        setDialogState(() {
                          if (checked) {
                            selectedLanguages.add('en');
                          } else {
                            selectedLanguages.remove('en');
                          }
                        });
                      },
                      colorScheme: colorScheme,
                    ),
                    const SizedBox(height: 8),
                    _buildLanguageSelectionCard(
                      langCode: 'si',
                      langName: 'Sinhala',
                      current: currentSi,
                      replacement: repSi,
                      isSelected: selectedLanguages.contains('si'),
                      onToggle: (checked) {
                        setDialogState(() {
                          if (checked) {
                            selectedLanguages.add('si');
                          } else {
                            selectedLanguages.remove('si');
                          }
                        });
                      },
                      colorScheme: colorScheme,
                    ),
                    const SizedBox(height: 8),
                    _buildLanguageSelectionCard(
                      langCode: 'ta',
                      langName: 'Tamil',
                      current: currentTa,
                      replacement: repTa,
                      isSelected: selectedLanguages.contains('ta'),
                      onToggle: (checked) {
                        setDialogState(() {
                          if (checked) {
                            selectedLanguages.add('ta');
                          } else {
                            selectedLanguages.remove('ta');
                          }
                        });
                      },
                      colorScheme: colorScheme,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Uncheck a label to keep its current text',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx, null),
                        child: const Text('Keep current', maxLines: 1),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: selectedCount == 0
                            ? null
                            : () => Navigator.pop(ctx, Set<String>.from(selectedLanguages)),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: Text(
                          'Update selected ($selectedCount)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildLanguageSelectionCard({
    required String langCode,
    required String langName,
    required String current,
    required String replacement,
    required bool isSelected,
    required ValueChanged<bool> onToggle,
    required ColorScheme colorScheme,
  }) {
    final hasDarkBg = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = hasDarkBg
        ? colorScheme.primaryContainer.withValues(alpha: 0.25)
        : const Color(0xFFF0F7FF);
    final unselectedBg = hasDarkBg
        ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.3)
        : Colors.transparent;

    final selectedBorder = colorScheme.primary.withValues(alpha: 0.4);
    final unselectedBorder = colorScheme.outlineVariant.withValues(alpha: 0.7);

    return Material(
      color: isSelected ? selectedBg : unselectedBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? selectedBorder : unselectedBorder,
          width: isSelected ? 1.4 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onToggle(!isSelected),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: isSelected,
                  onChanged: (v) => onToggle(v ?? false),
                  activeColor: colorScheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 1,
                height: 32,
                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      langName,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            current.isEmpty ? '(empty)' : current,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: isSelected
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.outline,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.outline,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            replacement,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? colorScheme.onSurface
                                  : colorScheme.onSurface.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageView(String path) {
    if (isAssetImagePath(path) || File(path).existsSync()) {
      return buildCardImage(
        path,
        fit: BoxFit.contain,
        cacheWidth: 640,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.broken_image_outlined, size: 40, color: Colors.grey),
      );
    }
    if (!NetworkPolicyService.instance.isOnlineEnabled) {
      return const Center(
        child: Icon(Icons.broken_image_outlined, size: 40, color: Colors.grey),
      );
    }
    return Image.network(
      path,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          const Icon(Icons.broken_image_outlined, size: 40, color: Colors.grey),
    );
  }

  Widget _buildLabelSection(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      key: TutorialService.instance.getKey('card_editor_labels_section'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: 1.0,
        ),
      ),
      child: Column(
        children: [
          TextField(
            controller: _controllerEn,
            decoration: InputDecoration(
              labelText: AppStrings.current.t('card.label.en'),
              hintText: 'e.g., Cat, Water, Happy',
              prefixIcon: const Icon(Icons.language_rounded, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controllerSi,
            decoration: InputDecoration(
              labelText: '${AppStrings.current.t('card.label.si')} (සිංහල)',
              hintText: 'e.g., පූසා, වතුර, සතුටුයි',
              prefixIcon: const Icon(Icons.translate_rounded, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controllerTa,
            decoration: InputDecoration(
              labelText: '${AppStrings.current.t('card.label.ta')} (தமிழ்)',
              hintText: 'e.g., பூனை, தண்ணீர், மகிழ்ச்சி',
              prefixIcon: const Icon(Icons.g_translate_rounded, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioSection(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      key: TutorialService.instance.getKey('card_editor_voice_section'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.mic_rounded, size: 18, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.current.t('card.voiceOptional'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    if (_isRecording) {
                      await _stopRecording();
                    } else {
                      await _startRecording();
                    }
                  },
                  icon: Icon(
                    _isRecording ? Icons.stop_rounded : Icons.fiber_manual_record,
                    size: 18,
                  ),
                  label: Text(
                    _isRecording
                        ? AppStrings.current.t('card.stopRecording')
                        : AppStrings.current.t('card.recordVoice'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    backgroundColor: _isRecording ? Colors.red : colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              if (widget.card.voicePath != null) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: _isPlaying ? 'Stop playback' : 'Play recording',
                  icon: Icon(_isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded),
                  onPressed: () async {
                    if (_isPlaying) {
                      await _stopPlayback();
                    } else {
                      await _startPlayback();
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Delete recording',
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                  onPressed: () {
                    setState(() {
                      widget.card.voicePath = null;
                    });
                  },
                ),
              ],
            ],
          ),
          if (_isRecording) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _recordProgress, color: Colors.red),
            const SizedBox(height: 4),
            Text(
              'Recording ${(_recordProgress * 15).ceil()}/15s',
              style: const TextStyle(
                fontSize: 11,
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPropertiesSection(BuildContext context) {
    final categoryItems = <String>{
      ...widget.categories,
      _selectedCategory,
    }.toList();

    Widget buildCategoryField() {
      return DropdownButtonFormField<String>(
        initialValue: _selectedCategory,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: AppStrings.current.t('card.category'),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        items: categoryItems
            .map(
              (cat) => DropdownMenuItem(
                value: cat,
                child: Text(cat, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: (value) {
          setState(() => _selectedCategory = value ?? 'General');
        },
      );
    }

    Widget buildTypeField() {
      return DropdownButtonFormField<String>(
        initialValue: _selectedType,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: AppStrings.current.t('card.type'),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        items: [
          DropdownMenuItem(
            value: 'word',
            child: Text(AppStrings.current.t('card.type.word'),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          DropdownMenuItem(
            value: 'folder',
            child: Text(AppStrings.current.t('card.type.folderCard'),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
        onChanged: (value) {
          setState(() => _selectedType = value ?? 'word');
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 340) {
          return Column(
            children: [
              buildCategoryField(),
              const SizedBox(height: 10),
              buildTypeField(),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: buildCategoryField()),
            const SizedBox(width: 10),
            Expanded(child: buildTypeField()),
          ],
        );
      },
    );
  }
}

class _MediaSourceTile extends StatelessWidget {
  final IconData? icon;
  final Widget? iconWidget;
  final String label;
  final Color accentColor;
  final bool isMuted;
  final VoidCallback onTap;

  const _MediaSourceTile({
    this.icon,
    this.iconWidget,
    required this.label,
    required this.accentColor,
    this.isMuted = false,
    required this.onTap,
  }) : assert(icon != null || iconWidget != null);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: isMuted
          ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
          : accentColor.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isMuted
                  ? colorScheme.outlineVariant
                  : accentColor.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              iconWidget ?? Icon(icon!, size: 20, color: accentColor),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isMuted
                        ? colorScheme.onSurfaceVariant
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
