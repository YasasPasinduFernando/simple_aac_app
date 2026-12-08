import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/app_localization_service.dart';
import '../services/card_storage_service.dart';
import '../widgets/styled_dialog_header.dart';
import 'app_permissions_helper.dart';

enum AnimatedMediaSource { recordVideo, galleryVideo, existingGif }

class GifConversionResult {
  final String outputPath;
  final int durationMs;
  final int encodedDurationMs;
  final bool trimmed;
  final int frameCount;
  final int sizeBytes;

  const GifConversionResult({
    required this.outputPath,
    required this.durationMs,
    this.encodedDurationMs = 0,
    this.trimmed = false,
    required this.frameCount,
    required this.sizeBytes,
  });

  factory GifConversionResult.fromMap(Map<dynamic, dynamic> raw) {
    return GifConversionResult(
      outputPath: raw['outputPath']?.toString() ?? '',
      durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
      encodedDurationMs: (raw['encodedDurationMs'] as num?)?.toInt() ?? 0,
      trimmed: raw['trimmed'] == true,
      frameCount: (raw['frameCount'] as num?)?.toInt() ?? 0,
      sizeBytes: (raw['sizeBytes'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Shared offline helper to attach existing GIFs or <=30s video clips converted
/// into compact fair-quality animated GIFs for AAC cards and ZIP backups.
class AnimatedMediaHelper {
  static const MethodChannel _visionChannel = MethodChannel('aac_vision');
  static const Duration maxVideoDuration = Duration(seconds: 30);
  static const int maxClipDurationMs = 30500;
  static const int maxGifFileBytes = 15 * 1024 * 1024;
  static final ImagePicker _defaultPicker = ImagePicker();
  static bool _isBusy = false;
  static int _activeOpId = 0;

  @visibleForTesting
  static Future<XFile?> Function(ImageSource source, {Duration? maxDuration})?
      videoPickerOverride;

  @visibleForTesting
  static Future<String?> Function()? gifFilePickerOverride;

  @visibleForTesting
  static Future<int?> Function(String inputPath)? durationProbeOverride;

  @visibleForTesting
  static Function? converterOverride;

  @visibleForTesting
  static Future<void> Function(String sessionId)? cancelOverride;

  @visibleForTesting
  static Future<String> Function(String sourcePath, {required String cardId})?
      persistMediaOverride;

  @visibleForTesting
  static void resetTestHooks() {
    _isBusy = false;
    _activeOpId = 0;
    videoPickerOverride = null;
    gifFilePickerOverride = null;
    durationProbeOverride = null;
    converterOverride = null;
    cancelOverride = null;
    persistMediaOverride = null;
  }

  /// Checks whether bytes start with the standard GIF87a or GIF89a header.
  static bool isValidGifHeader(List<int> bytes) {
    if (bytes.length < 14) return false;
    final sig = String.fromCharCodes(bytes.sublist(0, 6));
    return sig == 'GIF89a' || sig == 'GIF87a';
  }

  static bool isValidGifFileSync(File file) {
    if (!file.existsSync()) return false;
    final len = file.lengthSync();
    if (len < 14 || len > maxGifFileBytes) return false;
    final raf = file.openSync();
    try {
      final header = raf.readSync(6);
      if (header.length < 6) return false;
      final sig = String.fromCharCodes(header);
      return sig == 'GIF89a' || sig == 'GIF87a';
    } finally {
      raf.closeSync();
    }
  }

  static bool _isKnownNonGifExtension(String path) {
    final lower = path.toLowerCase();
    const nonGifExts = [
      '.jpg', '.jpeg', '.png', '.webp', '.heic', '.heif', '.bmp',
      '.mp4', '.mov', '.m4v', '.mkv', '.avi', '.3gp', '.webm',
      '.pdf', '.zip', '.txt', '.json',
    ];
    return nonGifExts.any(lower.endsWith);
  }

  static bool _isKnownNonVideoExtension(String path) {
    final lower = path.toLowerCase();
    const nonVideoExts = [
      '.gif', '.jpg', '.jpeg', '.png', '.webp', '.heic', '.heif', '.bmp',
      '.pdf', '.zip', '.txt', '.json', '.svg',
    ];
    return nonVideoExts.any(lower.endsWith);
  }

  /// Lets the user choose Record Video (<=30s), Gallery Video (<=30s), or Existing GIF,
  /// converts videos offline into compact GIFs, validates integrity, and returns saved card media path.
  static Future<String?> pickOrCreateAnimatedGif(
    BuildContext context, {
    required String cardId,
    void Function(String? statusMessage)? onStatusChanged,
  }) async {
    if (_isBusy) return null;
    _isBusy = true;
    final opId = ++_activeOpId;
    final s = AppStrings.current;
    try {
      final source = await showDialog<AnimatedMediaSource>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          title: StyledDialogHeader(
            icon: Icons.gif_box_rounded,
            title: s.t('gif.menu.title'),
            subtitle: s.t('gif.menu.subtitle'),
            accentColor: Theme.of(ctx).colorScheme.secondary,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DialogOptionTile(
                  icon: Icons.videocam_rounded,
                  title: s.t('gif.record.title'),
                  subtitle: s.t('gif.record.subtitle'),
                  onTap: () => Navigator.pop(ctx, AnimatedMediaSource.recordVideo),
                ),
                DialogOptionTile(
                  icon: Icons.video_library_rounded,
                  title: s.t('gif.chooseVideo.title'),
                  subtitle: s.t('gif.chooseVideo.subtitle'),
                  onTap: () => Navigator.pop(ctx, AnimatedMediaSource.galleryVideo),
                ),
                DialogOptionTile(
                  icon: Icons.gif_rounded,
                  title: s.t('gif.chooseGif.title'),
                  subtitle: s.t('gif.chooseGif.subtitle'),
                  onTap: () => Navigator.pop(ctx, AnimatedMediaSource.existingGif),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('common.cancel')),
            ),
          ],
        ),
      );

      if (source == null || !context.mounted || opId != _activeOpId) return null;

      if (source == AnimatedMediaSource.existingGif) {
        return await _pickExistingGif(
          context,
          cardId: cardId,
          onStatusChanged: onStatusChanged,
        );
      }

      final cameraSource = source == AnimatedMediaSource.recordVideo
          ? ImageSource.camera
          : ImageSource.gallery;
      return await _pickAndConvertVideo(
        context,
        source: cameraSource,
        cardId: cardId,
        onStatusChanged: onStatusChanged,
      );
    } finally {
      onStatusChanged?.call(null);
      if (opId == _activeOpId) {
        _isBusy = false;
      }
    }
  }

  static Future<String?> _pickExistingGif(
    BuildContext context, {
    required String cardId,
    void Function(String? statusMessage)? onStatusChanged,
  }) async {
    final s = AppStrings.current;
    final allowed = await AppPermissionsHelper.ensureLegacyStorageIfNeeded(context);
    if (!allowed || !context.mounted) return null;

    Directory? tempDir;
    try {
      String? pickedPath = gifFilePickerOverride != null
          ? await gifFilePickerOverride!()
          : null;

      if (gifFilePickerOverride == null) {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['gif'],
          withData: false,
        );
        if (result == null || result.files.isEmpty) return null;
        final pickedFile = result.files.first;
        pickedPath = pickedFile.path;
        if ((pickedPath == null || !File(pickedPath).existsSync()) &&
            pickedFile.bytes != null) {
          tempDir = Directory.systemTemp.createTempSync('aac_gif_pick_');
          final tmp = File('${tempDir.path}/picked.gif');
          tmp.writeAsBytesSync(pickedFile.bytes!, flush: true);
          pickedPath = tmp.path;
        }
      }

      if (pickedPath == null || !context.mounted) return null;
      if (_isKnownNonGifExtension(pickedPath)) {
        _showSnack(context, s.t('gif.error.unsupportedFile'));
        return null;
      }
      final file = File(pickedPath);
      if (!file.existsSync()) {
        _showSnack(context, s.t('gif.error.readFailed'));
        return null;
      }

      final len = file.lengthSync();
      if (len > maxGifFileBytes) {
        if (context.mounted) {
          _showSnack(context, s.t('gif.error.tooLarge'));
        }
        return null;
      }

      if (!isValidGifFileSync(file)) {
        if (context.mounted) {
          _showSnack(context, s.t('gif.error.invalidGif'));
        }
        return null;
      }

      onStatusChanged?.call(s.t('media.status.preparingGif'));
      final savedPath = await _persistGif(file.path, cardId: cardId);
      return savedPath;
    } catch (e) {
      debugPrint('[AnimatedMediaHelper] GIF pick failed: $e');
      if (context.mounted) {
        _showSnack(context, s.t('gif.error.loadFailed'));
      }
      return null;
    } finally {
      onStatusChanged?.call(null);
      if (tempDir != null) {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    }
  }

  static Future<bool> _confirmTrimLongVideo(
    BuildContext context, {
    required int durationMs,
  }) async {
    final s = AppStrings.current;
    final seconds = (durationMs / 1000).round();
    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        title: StyledDialogHeader(
          icon: Icons.timelapse_rounded,
          title: s.t('gif.tooLong.title'),
          subtitle: s.t('gif.tooLong.selectedDuration', {'seconds': '$seconds'}),
          accentColor: Theme.of(ctx).colorScheme.tertiary,
        ),
        content: Text(
          s.t('gif.tooLong.body'),
          style: TextStyle(
            fontSize: 13.5,
            height: 1.4,
            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t('common.cancel')),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.content_cut_rounded, size: 18),
            label: Text(s.t('gif.tooLong.useFirst30s')),
          ),
        ],
      ),
    );
    return choice == true;
  }

  static Future<int?> _probeVideoDurationMs(String inputPath) async {
    final customProbe = durationProbeOverride;
    if (customProbe != null) {
      return customProbe(inputPath);
    }
    if (converterOverride != null || !Platform.isAndroid) {
      return null;
    }
    try {
      final raw = await _visionChannel.invokeMethod<dynamic>(
        'probeVideoDuration',
        {'inputPath': inputPath},
      );
      return (raw as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _pickAndConvertVideo(
    BuildContext context, {
    required ImageSource source,
    required String cardId,
    void Function(String? statusMessage)? onStatusChanged,
  }) async {
    final s = AppStrings.current;
    final allowed = source == ImageSource.camera
        ? await AppPermissionsHelper.ensureVideoRecordingPermissions(context)
        : await AppPermissionsHelper.ensureLegacyStorageIfNeeded(context);
    if (!allowed || !context.mounted) return null;

    Directory? workDir;
    NavigatorState? rootNavigator;
    var progressOpen = false;

    void closeProgress() {
      final nav = rootNavigator;
      if (progressOpen && nav != null && nav.mounted) {
        nav.pop();
        progressOpen = false;
      }
    }

    try {
      final XFile? picked;
      try {
        picked = videoPickerOverride != null
            ? await videoPickerOverride!(source, maxDuration: maxVideoDuration)
            : await _defaultPicker.pickVideo(
                source: source,
                maxDuration: maxVideoDuration,
              );
      } catch (e) {
        debugPrint('[AnimatedMediaHelper] video pick launch failed: $e');
        if (context.mounted) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              title: StyledDialogHeader(
                icon: Icons.videocam_rounded,
                title: s.t('gif.captureFailed.title'),
                subtitle: s.t('gif.captureFailed.subtitle'),
                accentColor: Theme.of(ctx).colorScheme.error,
              ),
              content: Text(
                s.t('gif.captureFailed.body'),
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(s.t('common.cancel')),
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
        }
        return null;
      }
      if (picked == null || !context.mounted) return null;
      final pickedFile = picked;
      if (_isKnownNonVideoExtension(pickedFile.path)) {
        _showSnack(context, s.t('gif.error.unsupportedVideo'));
        return null;
      }

      onStatusChanged?.call(s.t('media.status.processingVideo'));
      var trimToLimit = false;
      final probedMs = await _probeVideoDurationMs(pickedFile.path);
      if (!context.mounted) return null;
      if (probedMs != null && probedMs > maxClipDurationMs) {
        onStatusChanged?.call(null);
        final okTrim = await _confirmTrimLongVideo(
          context,
          durationMs: probedMs,
        );
        if (!okTrim || !context.mounted) return null;
        trimToLimit = true;
      }

      workDir = Directory.systemTemp.createTempSync('aac_video_gif_');
      final outGifPath = '${workDir.path}/clip.gif';
      final sessionId = 'gif_${DateTime.now().microsecondsSinceEpoch}';
      var isCancelled = false;

      Future<void> requestCancel() async {
        if (isCancelled) return;
        isCancelled = true;
        await _cancelVideoToGif(sessionId);
      }

      Future<GifConversionResult> runConversion(bool trim) {
        onStatusChanged?.call(
          trim
              ? s.t('media.status.trimmingVideo')
              : s.t('media.status.convertingGif'),
        );
        rootNavigator = Navigator.of(context, rootNavigator: true);
        progressOpen = true;
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          useRootNavigator: true,
          builder: (ctx) => _GifProgressDialog(
            trim: trim,
            onCancel: requestCancel,
          ),
        );
        return _convertVideoToGif(
          inputPath: pickedFile.path,
          outputPath: outGifPath,
          trimToLimit: trim,
          sessionId: sessionId,
        );
      }

      GifConversionResult result;
      try {
        result = await runConversion(trimToLimit);
      } on PlatformException catch (e) {
        closeProgress();
        if (e.code == 'CANCELLED' || isCancelled) {
          debugPrint('[AnimatedMediaHelper] GIF conversion cancelled by user.');
          return null;
        }
        if (e.code == 'VIDEO_TOO_LONG' && !trimToLimit && context.mounted) {
          onStatusChanged?.call(null);
          final rawDuration =
              (e.details is Map ? (e.details['durationMs'] as num?)?.toInt() : null) ??
                  35000;
          final okTrim = await _confirmTrimLongVideo(
            context,
            durationMs: rawDuration,
          );
          if (!okTrim || !context.mounted) return null;
          trimToLimit = true;
          result = await runConversion(true);
        } else {
          rethrow;
        }
      }

      closeProgress();
      if (isCancelled) return null;

      final outFile = File(result.outputPath);
      if (!isValidGifFileSync(outFile)) {
        if (context.mounted) {
          _showSnack(context, s.t('gif.error.invalidOutput'));
        }
        return null;
      }

      final savedPath = await _persistGif(outFile.path, cardId: cardId);
      if (trimToLimit && context.mounted) {
        _showSnack(context, s.t('gif.savedFirst30s'));
      }
      return savedPath;
    } on PlatformException catch (e) {
      closeProgress();
      if (e.code == 'CANCELLED') return null;
      if (!context.mounted) return null;
      _showSnack(
        context,
        e.message ?? s.t('gif.error.convertFailed'),
      );
      return null;
    } catch (e) {
      closeProgress();
      debugPrint('[AnimatedMediaHelper] Video to GIF failed: $e');
      if (context.mounted) {
        _showSnack(context, s.t('gif.error.convertFailed'));
      }
      return null;
    } finally {
      closeProgress();
      onStatusChanged?.call(null);
      if (workDir != null) {
        try {
          workDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    }
  }

  static Future<GifConversionResult> _convertVideoToGif({
    required String inputPath,
    required String outputPath,
    bool trimToLimit = false,
    String? sessionId,
  }) async {
    final custom = converterOverride;
    if (custom != null) {
      try {
        return await (custom as dynamic)(
          inputPath: inputPath,
          outputPath: outputPath,
          trimToLimit: trimToLimit,
          sessionId: sessionId,
        );
      } on NoSuchMethodError {
        return await (custom as dynamic)(
          inputPath: inputPath,
          outputPath: outputPath,
          trimToLimit: trimToLimit,
        );
      }
    }
    if (!Platform.isAndroid) {
      throw PlatformException(
        code: 'UNSUPPORTED_PLATFORM',
        message: 'Video-to-GIF conversion runs offline on Android devices.',
      );
    }
    final raw = await _visionChannel.invokeMapMethod<dynamic, dynamic>(
      'convertVideoToGif',
      {
        'inputPath': inputPath,
        'outputPath': outputPath,
        'trimToLimit': trimToLimit,
        'sessionId': sessionId,
      },
    );
    if (raw == null) {
      throw PlatformException(
        code: 'GIF_ENCODE_FAILED',
        message: 'GIF converter returned empty result.',
      );
    }
    return GifConversionResult.fromMap(raw);
  }

  static Future<void> _cancelVideoToGif(String sessionId) async {
    final custom = cancelOverride;
    if (custom != null) {
      await custom(sessionId);
      return;
    }
    if (!Platform.isAndroid) return;
    try {
      await _visionChannel.invokeMethod<void>(
        'cancelVideoToGif',
        {'sessionId': sessionId},
      );
    } catch (e) {
      debugPrint('[AnimatedMediaHelper] cancel invocation failed: $e');
    }
  }

  static Future<String> _persistGif(
    String sourcePath, {
    required String cardId,
  }) {
    final custom = persistMediaOverride;
    if (custom != null) {
      return custom(sourcePath, cardId: cardId);
    }
    return CardStorageService.persistMediaFile(
      sourcePath,
      cardId: cardId,
      mediaType: 'images',
    );
  }

  static void _showSnack(BuildContext context, String msg) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }
}

class _GifProgressDialog extends StatefulWidget {
  final bool trim;
  final Future<void> Function() onCancel;

  const _GifProgressDialog({
    Key? key,
    required this.trim,
    required this.onCancel,
  }) : super(key: key);

  @override
  State<_GifProgressDialog> createState() => _GifProgressDialogState();
}

class _GifProgressDialogState extends State<_GifProgressDialog> {
  bool _isStopping = false;

  Future<void> _triggerCancel() async {
    if (_isStopping) return;
    setState(() {
      _isStopping = true;
    });
    await widget.onCancel();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.current;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.movie_creation_outlined,
                color: theme.colorScheme.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.trim
                        ? s.t('gif.progress.trimmingTitle')
                        : s.t('gif.progress.creatingTitle'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.trim
                        ? s.t('gif.progress.trimmingSub')
                        : s.t('gif.progress.creatingSub'),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: s.t('common.cancel'),
              visualDensity: VisualDensity.compact,
              onPressed: _isStopping ? null : _triggerCancel,
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isStopping
                  ? s.t('gif.progress.stopping')
                  : s.t('media.status.processingVideo'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _isStopping
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: const LinearProgressIndicator(minHeight: 6),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isStopping ? null : _triggerCancel,
              icon: _isStopping
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.close_rounded, size: 16),
              label: Text(
                _isStopping
                    ? s.t('gif.progress.stopping')
                    : s.t('gif.progress.cancelBtn'),
                style: const TextStyle(fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
