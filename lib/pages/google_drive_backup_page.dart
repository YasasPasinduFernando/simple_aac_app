import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../services/app_localization_service.dart';
import '../services/backup_service.dart';
import '../services/caregiver_lock_service.dart';
import '../services/google_drive_backup_service.dart';
import '../utils/drive_backup_strings.dart';
import '../widgets/dialog_scrollbar.dart';
import '../widgets/styled_dialog_header.dart';

/// Dedicated Google Drive Backup settings page using `drive.appdata` (`appDataFolder`).
class GoogleDriveBackupPage extends StatefulWidget {
  final String language;
  final int cardCount;
  final int folderCount;
  final Future<List<int>?> Function()? onBuildBackupZip;
  final Future<void> Function(List<int> zipBytes)? onApplyFullRestore;
  final Future<File?> Function()? onBuildBackupZipFile;
  final Future<void> Function(File zipFile)? onApplyFullRestoreFile;

  const GoogleDriveBackupPage({
    Key? key,
    required this.language,
    required this.cardCount,
    required this.folderCount,
    this.onBuildBackupZip,
    this.onApplyFullRestore,
    this.onBuildBackupZipFile,
    this.onApplyFullRestoreFile,
  }) : super(key: key);

  @override
  State<GoogleDriveBackupPage> createState() => _GoogleDriveBackupPageState();
}

class _GoogleDriveBackupPageState extends State<GoogleDriveBackupPage> {
  String? _connectedEmail;
  DateTime? _lastBackupTime;
  int? _lastBackupSizeBytes;
  List<CloudBackupMetadata> _cloudBackups = const [];
  bool _isLoading = true;
  bool _isBusy = false;
  String? _busyLabel;
  double? _transferProgress;
  StreamSubscription<DriveTransferProgressEvent>? _progressSub;

  DriveBackupStrings get _s => DriveBackupStrings(widget.language);

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _progressSub = GoogleDriveBackupService.progressEvents.listen((event) {
      if (!mounted || !_isBusy) return;
      setState(() {
        _transferProgress = event.fraction;
      });
    });
    _loadInitialState();
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialState() async {
    final email = await GoogleDriveBackupService.getConnectedEmail();
    DateTime? lastTime;
    int? lastSize;
    if (email != null) {
      final info = await GoogleDriveBackupService.getLastBackupInfo(email);
      lastTime = info.time;
      lastSize = info.sizeBytes;
    }
    if (!mounted) return;
    setState(() {
      _connectedEmail = email;
      _lastBackupTime = lastTime;
      _lastBackupSizeBytes = lastSize;
      _isLoading = false;
    });
    if (email != null) {
      await _refreshRemoteBackupsSilently(email);
    }
  }

  Future<void> _refreshRemoteBackupsSilently(String email) async {
    try {
      final env = await GoogleDriveBackupService.checkEnvironment();
      if (!env.hasGms || !env.isOnline) return;
      final res = await GoogleDriveBackupService.listCloudBackups(email);
      if (!mounted || res.errorCode != null) return;
      setState(() {
        _cloudBackups = res.files;
        if (res.files.isNotEmpty) {
          _lastBackupTime = res.files.first.modifiedTime ?? _lastBackupTime;
          _lastBackupSizeBytes = res.files.first.sizeBytes;
        }
      });
      if (res.files.isNotEmpty) {
        await GoogleDriveBackupService.saveLastBackupInfo(
            email, res.files.first);
      }
    } catch (_) {}
  }

  Future<bool> _authenticateCaregiver(String title, String reason) async {
    if (!CaregiverLockService.instance.isEnabled) return true;
    return CaregiverLockService.instance.authenticate(
      context,
      title: title,
      reason: reason,
    );
  }

  Future<String?> _connectOrSwitchAccount() async {
    final env = await GoogleDriveBackupService.checkEnvironment();
    if (!env.hasGms) {
      await _showError(GoogleDriveErrorMapper.fromCode('GMS_UNAVAILABLE'));
      return null;
    }

    final acct = await GoogleDriveBackupService.chooseGoogleAccount();
    if (!mounted) return null;
    if (acct.cancelled) return null;
    if (acct.email == null || acct.email!.isEmpty) {
      await _showError(
        GoogleDriveErrorMapper.fromCode(acct.errorCode ?? 'NO_ACCOUNT'),
      );
      return null;
    }

    final email = acct.email!;
    final auth = await GoogleDriveBackupService.authorizeDriveAppData(email);
    if (!mounted) return null;
    if (auth.cancelled) return null;
    if (!auth.authorized) {
      await _showError(
        GoogleDriveErrorMapper.fromCode(auth.errorCode ?? 'AUTH_FAILED'),
        onReconnect: () => _connectOrSwitchAccount(),
      );
      return null;
    }

    await GoogleDriveBackupService.setConnectedEmail(email);
    final info = await GoogleDriveBackupService.getLastBackupInfo(email);
    if (!mounted) return null;
    setState(() {
      _connectedEmail = email;
      _lastBackupTime = info.time;
      _lastBackupSizeBytes = info.sizeBytes;
      _cloudBackups = const [];
    });
    await _refreshRemoteBackupsSilently(email);
    return email;
  }

  Future<void> _disconnectAccount() async {
    final email = _connectedEmail;
    if (email == null) return;
    final allowed = await _authenticateCaregiver(
      _s.disconnectAccount,
      'Confirm phone lock to disconnect your Google account',
    );
    if (!allowed || !mounted) return;

    await GoogleDriveBackupService.disconnectAccount(email);
    if (!mounted) return;
    setState(() {
      _connectedEmail = null;
      _lastBackupTime = null;
      _lastBackupSizeBytes = null;
      _cloudBackups = const [];
    });
  }

  Future<void> _backUpNow() async {
    if (_isBusy) return;
    final allowed = await _authenticateCaregiver(
      _s.backUpNow,
      'Confirm phone lock to back up to Google Drive',
    );
    if (!allowed || !mounted) return;

    var email = _connectedEmail;
    email ??= await _connectOrSwitchAccount();
    if (email == null || !mounted) return;

    final env = await GoogleDriveBackupService.checkEnvironment();
    if (!env.hasGms) {
      await _showError(GoogleDriveErrorMapper.fromCode('GMS_UNAVAILABLE'));
      return;
    }
    if (!env.isOnline) {
      await _showError(
        GoogleDriveErrorMapper.fromCode('NETWORK_UNAVAILABLE'),
        onRetry: _backUpNow,
      );
      return;
    }

    final auth = await GoogleDriveBackupService.authorizeDriveAppData(email);
    if (!mounted) return;
    if (auth.cancelled) return;
    if (!auth.authorized) {
      await _showError(
        GoogleDriveErrorMapper.fromCode(auth.errorCode ?? 'AUTH_EXPIRED'),
        onReconnect: () async {
          final next = await _connectOrSwitchAccount();
          if (next != null && mounted) await _backUpNow();
        },
      );
      return;
    }

    setState(() {
      _isBusy = true;
      _busyLabel = 'Preparing backup archive...';
      _transferProgress = null;
    });

    File? tempZip;
    try {
      if (widget.onBuildBackupZipFile != null) {
        tempZip = await widget.onBuildBackupZipFile!();
      } else if (widget.onBuildBackupZip != null) {
        final zipBytes = await widget.onBuildBackupZip!();
        if (zipBytes != null && zipBytes.isNotEmpty) {
          final tempDir = await getTemporaryDirectory();
          tempZip = File(
            '${tempDir.path}/gdrive_upload_${DateTime.now().microsecondsSinceEpoch}.zip',
          );
          await tempZip.writeAsBytes(zipBytes, flush: true);
        }
      }
      if (!mounted) return;
      if (tempZip == null || !await tempZip.exists() || await tempZip.length() <= 0) {
        await _showError(
          GoogleDriveErrorMapper.fromCode('INVALID_OR_INCOMPATIBLE'),
          onRetry: _backUpNow,
        );
        return;
      }
      final info = await BackupService.inspectBackupZipFile(tempZip);
      if (!mounted) return;
      if (!info.isValid) {
        await _showError(
          GoogleDriveErrorMapper.fromCode('CORRUPTED_BACKUP'),
        );
        return;
      }

      if (!mounted) return;
      setState(() {
        _busyLabel = 'Uploading to Google Drive...';
        _transferProgress = 0.0;
      });

      final fileName = GoogleDriveBackupService.formatBackupFilename();
      final res = await GoogleDriveBackupService.uploadBackup(
        email: email,
        filePath: tempZip.path,
        fileName: fileName,
        cardCount: widget.cardCount,
        folderCount: widget.folderCount,
      );
      if (!mounted) return;

      if (res.cancelled) return;
      if (res.uploaded == null) {
        await _showError(
          GoogleDriveErrorMapper.fromCode(res.errorCode),
          onRetry: _backUpNow,
          onReconnect: () async {
            final next = await _connectOrSwitchAccount();
            if (next != null && mounted) await _backUpNow();
          },
        );
        return;
      }

      final meta = res.uploaded!;
      setState(() {
        _lastBackupTime = meta.modifiedTime ?? DateTime.now();
        _lastBackupSizeBytes = meta.sizeBytes;
      });
      await _refreshRemoteBackupsSilently(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.current.t(
              'toast.driveBackupUploaded',
              {'size': _formatBytes(meta.sizeBytes)},
            ),
          ),
        ),
      );
    } finally {
      try {
        if (tempZip != null && await tempZip.exists()) {
          await tempZip.delete();
        }
      } catch (_) {}
      if (mounted) {
        setState(() {
          _isBusy = false;
          _busyLabel = null;
          _transferProgress = null;
        });
      }
    }
  }

  Future<void> _restoreFromDrive() async {
    if (_isBusy) return;
    final allowed = await _authenticateCaregiver(
      _s.restoreFromDrive,
      'Confirm phone lock to restore from Google Drive',
    );
    if (!allowed || !mounted) return;

    var email = _connectedEmail;
    email ??= await _connectOrSwitchAccount();
    if (email == null || !mounted) return;

    final env = await GoogleDriveBackupService.checkEnvironment();
    if (!env.hasGms) {
      await _showError(GoogleDriveErrorMapper.fromCode('GMS_UNAVAILABLE'));
      return;
    }
    if (!env.isOnline) {
      await _showError(
        GoogleDriveErrorMapper.fromCode('NETWORK_UNAVAILABLE'),
        onRetry: _restoreFromDrive,
      );
      return;
    }

    final auth = await GoogleDriveBackupService.authorizeDriveAppData(email);
    if (!mounted) return;
    if (auth.cancelled) return;
    if (!auth.authorized) {
      await _showError(
        GoogleDriveErrorMapper.fromCode(auth.errorCode ?? 'AUTH_EXPIRED'),
        onReconnect: () async {
          final next = await _connectOrSwitchAccount();
          if (next != null && mounted) await _restoreFromDrive();
        },
      );
      return;
    }

    setState(() {
      _isBusy = true;
      _busyLabel = 'Checking Google Drive backups...';
      _transferProgress = null;
    });

    CloudBackupMetadata? chosenBackup;
    try {
      final listRes = await GoogleDriveBackupService.listCloudBackups(email);
      if (!mounted) return;
      if (listRes.errorCode != null) {
        await _showError(
          GoogleDriveErrorMapper.fromCode(listRes.errorCode),
          onRetry: _restoreFromDrive,
        );
        return;
      }
      if (listRes.files.isEmpty) {
        await _showError(GoogleDriveErrorMapper.fromCode('NO_BACKUP_FOUND'));
        return;
      }
      setState(() {
        _cloudBackups = listRes.files;
        _isBusy = false;
        _busyLabel = null;
      });

      if (listRes.files.length == 1) {
        chosenBackup = listRes.files.first;
      } else {
        chosenBackup = await _pickCloudBackup(listRes.files);
      }
    } finally {
      if (mounted && chosenBackup == null) {
        setState(() {
          _isBusy = false;
          _busyLabel = null;
          _transferProgress = null;
        });
      }
    }

    if (chosenBackup == null || !mounted) return;

    setState(() {
      _isBusy = true;
      _busyLabel = 'Downloading backup from Google Drive...';
      _transferProgress = 0.0;
    });

    File? stagedFile;
    try {
      final dl = await GoogleDriveBackupService.downloadBackup(
        email: email,
        backup: chosenBackup,
      );
      if (!mounted) return;
      if (dl.cancelled) return;
      if (dl.file == null) {
        await _showError(
          GoogleDriveErrorMapper.fromCode(dl.errorCode),
          onRetry: _restoreFromDrive,
        );
        return;
      }
      stagedFile = dl.file!;
      final info = await BackupService.inspectBackupZipFile(stagedFile);
      if (!mounted) return;

      if (info.isCardPackage) {
        await _showError(
            GoogleDriveErrorMapper.fromCode('WRONG_PACKAGE_TYPE'));
        return;
      }
      if (!info.isValid) {
        await _showError(GoogleDriveErrorMapper.fromCode('CORRUPTED_BACKUP'));
        return;
      }

      setState(() {
        _isBusy = false;
        _busyLabel = null;
        _transferProgress = null;
      });

      if (widget.onApplyFullRestoreFile != null) {
        await widget.onApplyFullRestoreFile!(stagedFile);
      } else if (widget.onApplyFullRestore != null) {
        final bytes = await stagedFile.readAsBytes();
        await widget.onApplyFullRestore!(bytes);
      }
    } finally {
      try {
        if (stagedFile != null && await stagedFile.exists()) {
          await stagedFile.delete();
        }
      } catch (_) {}
      if (mounted) {
        setState(() {
          _isBusy = false;
          _busyLabel = null;
          _transferProgress = null;
        });
      }
    }
  }

  Future<CloudBackupMetadata?> _pickCloudBackup(
      List<CloudBackupMetadata> backups) {
    return showDialog<CloudBackupMetadata>(
      context: context,
      builder: (ctx) => ResponsiveScrollDialog(
        borderRadius: 20,
        maxWidth: 420,
        title: StyledDialogHeader(
          icon: Icons.cloud_download_outlined,
          title: _s.chooseBackupTitle,
          subtitle: _connectedEmail,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: backups.asMap().entries.map((entry) {
            final idx = entry.key;
            final b = entry.value;
            final dateStr = b.modifiedTime != null
                ? _formatTimestamp(b.modifiedTime!.toLocal())
                : b.name;
            final details = [
              _formatBytes(b.sizeBytes),
              if (b.cardCount > 0) '${b.cardCount} cards',
              if (idx == 0) 'Latest',
            ].join(' • ');
            return DialogOptionTile(
              icon: idx == 0
                  ? Icons.cloud_done_rounded
                  : Icons.history_rounded,
              title: dateStr,
              subtitle: details,
              onTap: () => Navigator.of(ctx).pop(b),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: Text(_s.cancel),
          ),
        ],
      ),
    );
  }

  Future<void> _showError(
    GoogleDriveErrorInfo info, {
    VoidCallback? onRetry,
    VoidCallback? onReconnect,
  }) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: StyledDialogHeader(
          icon: Icons.warning_amber_rounded,
          title: info.title,
          accentColor: Theme.of(ctx).colorScheme.error,
        ),
        content: Text(info.message, style: const TextStyle(fontSize: 13.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_s.cancel),
          ),
          if (info.needsReauth && onReconnect != null)
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                onReconnect();
              },
              child: Text(_s.connectAccount),
            )
          else if (info.canRetry && onRetry != null)
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                onRetry();
              },
              child: Text(_s.retry),
            ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _formatTimestamp(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_s.pageTitle),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: DialogScrollbar(
                  controller: _scrollController,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildStatusCard(colorScheme),
                        const SizedBox(height: 14),
                        _buildAccountCard(colorScheme),
                        const SizedBox(height: 14),
                        _buildActionsCard(colorScheme),
                        const SizedBox(height: 14),
                        _buildPrivacyCard(colorScheme),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildStatusCard(ColorScheme colorScheme) {
    final hasBackup = _lastBackupTime != null;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.add_to_drive_rounded,
                    color: colorScheme.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _s.lastBackupLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasBackup
                            ? _formatTimestamp(_lastBackupTime!.toLocal())
                            : _s.noCloudBackupYet,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_lastBackupSizeBytes != null &&
                          _lastBackupSizeBytes! > 0)
                        Text(
                          'Size: ${_formatBytes(_lastBackupSizeBytes!)}'
                          '${_cloudBackups.length > 1 ? " • ${_cloudBackups.length} backups in Drive" : ""}',
                          style: TextStyle(
                            fontSize: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (_isBusy) ...[
              const SizedBox(height: 14),
              Text(
                _busyLabel ?? 'Working...',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _transferProgress, minHeight: 7),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: GoogleDriveBackupService.cancelActiveTransfer,
                  child: Text(_s.cancel),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAccountCard(ColorScheme colorScheme) {
    final connected = _connectedEmail != null;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.account_circle_outlined,
                  color: connected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _s.googleAccountLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        _connectedEmail ?? _s.notConnected,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('gdrive_connect_btn'),
                  onPressed: _isBusy ? null : _connectOrSwitchAccount,
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  label: Text(
                    connected ? _s.changeAccount : _s.connectAccount,
                  ),
                ),
                if (connected)
                  TextButton.icon(
                    key: const ValueKey('gdrive_disconnect_btn'),
                    onPressed: _isBusy ? null : _disconnectAccount,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(_s.disconnectAccount),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsCard(ColorScheme colorScheme) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              key: const ValueKey('gdrive_backup_now_btn'),
              onPressed: _isBusy ? null : _backUpNow,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.cloud_upload_rounded),
              label: Text(_s.backUpNow),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey('gdrive_restore_btn'),
              onPressed: _isBusy ? null : _restoreFromDrive,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.cloud_download_rounded),
              label: Text(_s.restoreFromDrive),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyCard(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_outlined, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _s.privacyHeading,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _s.privacyBody,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
