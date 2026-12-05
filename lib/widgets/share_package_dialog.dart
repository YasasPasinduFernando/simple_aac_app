import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../models/aac_card_model.dart';
import '../services/backup_service.dart';
import '../services/card_package_service.dart';
import '../services/nearby_sharing_service.dart';
import 'nearby_transfer_dialog.dart';
import 'styled_dialog_header.dart';

/// Compact export preview dialog for sharing a saved card or folder as a `.simpleaac.zip` package.
class SharePackageDialog extends StatefulWidget {
  final AACCard card;
  final String language;
  final Directory? outputDirOverride;

  const SharePackageDialog({
    Key? key,
    required this.card,
    required this.language,
    this.outputDirOverride,
  }) : super(key: key);

  static Future<void> show(
    BuildContext context, {
    required AACCard card,
    required String language,
  }) async {
    final nearbyRequest = await showDialog<_NearbyShareLaunchRequest>(
      context: context,
      barrierDismissible: true,
      builder: (_) => SharePackageDialog(card: card, language: language),
    );
    if (nearbyRequest == null || !context.mounted) return;
    await NearbyTransferDialog.showSend(
      context,
      filePath: nearbyRequest.filePath,
      title: nearbyRequest.title,
      language: language,
      offer: nearbyRequest.offer,
      onFallbackShareAsFile: () async {
        try {
          await BackupService.shareZipFile(
            nearbyRequest.filePath,
            chooserTitle:
                'Share ${card.isFolder ? "Folder" : "Card"} Package',
          );
        } catch (_) {}
      },
    );
  }

  @override
  State<SharePackageDialog> createState() => _SharePackageDialogState();
}

class _SharePackageDialogState extends State<SharePackageDialog> {
  final CardPackageCancellationToken _cancellationToken =
      CardPackageCancellationToken();

  bool _isPreparing = true;
  bool _isActionBusy = false;
  String? _errorMessage;
  CardPackageExportResult? _exportResult;
  int _photoCount = 0;
  int _gifCount = 0;
  int _voiceCount = 0;

  @override
  void initState() {
    super.initState();
    _countMediaTypes(widget.card);
    _preparePackage();
  }

  void _countMediaTypes(AACCard c) {
    final img = c.imagePath?.trim().toLowerCase() ?? '';
    if (img.isNotEmpty) {
      if (img.endsWith('.gif')) {
        _gifCount++;
      } else {
        _photoCount++;
      }
    }
    if ((c.voicePath?.trim() ?? '').isNotEmpty) {
      _voiceCount++;
    }
    for (final sub in c.subCards) {
      _countMediaTypes(sub);
    }
  }

  Future<Directory> _sharedPackagesDir() async {
    if (widget.outputDirOverride != null) {
      return widget.outputDirOverride!;
    }
    final temp = await getTemporaryDirectory();
    final dir = Directory('${temp.path}/shared_packages');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    // Clean up stale shared packages older than 24 hours so sharing targets can finish reading
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    await for (final entity in dir.list()) {
      if (entity is File) {
        try {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        } catch (_) {}
      }
    }
    return dir;
  }

  Future<void> _preparePackage() async {
    try {
      final outDir = await _sharedPackagesDir();
      final result = await CardPackageService.exportCardsToFile(
        itemsToExport: [widget.card],
        outputDir: outDir,
        packageName: widget.card.label,
        cancellationToken: _cancellationToken,
      );
      if (!mounted) return;
      setState(() {
        _exportResult = result;
        _isPreparing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e is CardPackageException
            ? e.message
            : 'Could not prepare package for sharing.';
        _isPreparing = false;
      });
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _sharePackage() async {
    final res = _exportResult;
    if (res == null || _isActionBusy) return;
    setState(() => _isActionBusy = true);
    try {
      await BackupService.shareZipFile(
        res.packageFile.path,
        mimeType: 'application/vnd.lk.yasas.simpleaac.package',
        chooserTitle:
            'Share ${widget.card.isFolder ? "Folder" : "Card"} Package',
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No compatible sharing app was found on this device.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionBusy = false);
    }
  }

  Future<void> _saveToFile() async {
    final res = _exportResult;
    if (res == null || _isActionBusy) return;
    setState(() => _isActionBusy = true);
    try {
      final fileName = res.packageFile.path.split('/').last;
      String? savedPath = await BackupService.saveFileToDownloads(
        res.packageFile.path,
        fileName,
      );
      if (savedPath == null) {
        final docs = await getApplicationDocumentsDirectory();
        final fallback = File('${docs.path}/$fileName');
        await res.packageFile.copy(fallback.path);
        savedPath = fallback.path;
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved package to $savedPath')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save package file.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionBusy = false);
    }
  }

  @override
  void dispose() {
    _cancellationToken.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final displayTitle = widget.card.getLabel(widget.language);
    final kindLabel = widget.card.isFolder ? 'Share Folder' : 'Share Card';

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: StyledDialogHeader(
        icon: Icons.ios_share_rounded,
        title: kindLabel,
        subtitle: displayTitle,
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: _isPreparing
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Preparing portable package...'),
                    ],
                  ),
                )
              : (_errorMessage != null
                  ? Text(
                      _errorMessage!,
                      style: TextStyle(color: colorScheme.error),
                    )
                  : Column(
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
                                '${_exportResult!.totalCardCount} ${_exportResult!.totalCardCount == 1 ? "card" : "cards"}'
                                '${_exportResult!.totalFolderCount > 0 ? " • ${_exportResult!.totalFolderCount} ${_exportResult!.totalFolderCount == 1 ? "folder" : "folders"}" : ""}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$_photoCount photos • $_gifCount GIFs • $_voiceCount recordings',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Package size: ${_formatBytes(_exportResult!.sizeBytes)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.tertiaryContainer
                                .withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: colorScheme.tertiary.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.privacy_tip_outlined,
                                size: 20,
                                color: colorScheme.onTertiaryContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'This package may include personal photos and recorded voices. Share only with the intended caregiver or therapist.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colorScheme.onTertiaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (NearbySharingService.isSupportedPlatform) ...[
                          DialogOptionTile(
                            key: const ValueKey('share_pkg_nearby_btn'),
                            icon: Icons.wifi_tethering_rounded,
                            title: 'Share Nearby',
                            subtitle:
                                'Send directly to another Simple AAC device',
                            onTap: _isActionBusy
                                ? () {}
                                : () {
                                    final res = _exportResult;
                                    if (res == null) return;
                                    final offer = NearbyTransferOffer(
                                      endpointId: '',
                                      title: displayTitle,
                                      packageType: widget.card.isFolder
                                          ? 'folder'
                                          : 'card',
                                      cardCount: res.totalCardCount,
                                      folderCount: res.totalFolderCount,
                                      mediaCount: _photoCount +
                                          _gifCount +
                                          _voiceCount,
                                      sizeBytes: res.sizeBytes,
                                      formatVersion: 1,
                                    );
                                    Navigator.of(context).pop(
                                      _NearbyShareLaunchRequest(
                                        filePath: res.packageFile.path,
                                        title: displayTitle,
                                        offer: offer,
                                      ),
                                    );
                                  },
                          ),
                          const SizedBox(height: 8),
                        ],
                        DialogOptionTile(
                          key: const ValueKey('share_pkg_share_btn'),
                          icon: Icons.share_rounded,
                          title: 'Share via Other Apps',
                          subtitle: 'Use available Android sharing options',
                          onTap: _isActionBusy ? () {} : _sharePackage,
                        ),
                        const SizedBox(height: 8),
                        DialogOptionTile(
                          key: const ValueKey('share_pkg_save_file_btn'),
                          icon: Icons.save_alt_rounded,
                          title: 'Save as File',
                          subtitle: 'Keep a portable copy for later',
                          onTap: _isActionBusy ? () {} : _saveToFile,
                        ),
                      ],
                    )),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isActionBusy
              ? null
              : () {
                  _cancellationToken.cancel();
                  Navigator.of(context).pop();
                },
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _NearbyShareLaunchRequest {
  final String filePath;
  final String title;
  final NearbyTransferOffer offer;

  const _NearbyShareLaunchRequest({
    required this.filePath,
    required this.title,
    required this.offer,
  });
}
