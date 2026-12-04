import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DriveSafCreateStatus {
  exported,
  cancelled,
  noProvider,
  error,
}

enum DriveSafOpenStatus {
  staged,
  cancelled,
  noProvider,
  error,
}

class DriveCreateResult {
  final DriveSafCreateStatus status;
  final int bytesWritten;
  final String? displayName;
  final String? providerAuthority;
  final String? errorCode;

  const DriveCreateResult({
    required this.status,
    this.bytesWritten = 0,
    this.displayName,
    this.providerAuthority,
    this.errorCode,
  });

  bool get isDriveProvider =>
      (providerAuthority ?? '').contains('com.google.android.apps.docs');

  factory DriveCreateResult.fromMap(Map<dynamic, dynamic> map) {
    final rawStatus = map['status']?.toString();
    final status = switch (rawStatus) {
      'exported' => DriveSafCreateStatus.exported,
      'cancelled' => DriveSafCreateStatus.cancelled,
      'no_provider' => DriveSafCreateStatus.noProvider,
      _ => DriveSafCreateStatus.error,
    };
    return DriveCreateResult(
      status: status,
      bytesWritten: (map['bytesWritten'] as num?)?.toInt() ?? 0,
      displayName: map['displayName']?.toString(),
      providerAuthority: map['providerAuthority']?.toString(),
      errorCode: map['code']?.toString(),
    );
  }
}

class DriveOpenResult {
  final DriveSafOpenStatus status;
  final String? filePath;
  final String? displayName;
  final int sizeBytes;
  final int expectedSizeBytes;
  final String? providerAuthority;
  final String? errorCode;

  const DriveOpenResult({
    required this.status,
    this.filePath,
    this.displayName,
    this.sizeBytes = 0,
    this.expectedSizeBytes = -1,
    this.providerAuthority,
    this.errorCode,
  });

  factory DriveOpenResult.fromMap(Map<dynamic, dynamic> map) {
    final rawStatus = map['status']?.toString();
    final status = switch (rawStatus) {
      'staged' => DriveSafOpenStatus.staged,
      'cancelled' => DriveSafOpenStatus.cancelled,
      'no_provider' => DriveSafOpenStatus.noProvider,
      _ => DriveSafOpenStatus.error,
    };
    return DriveOpenResult(
      status: status,
      filePath: map['filePath']?.toString(),
      displayName: map['displayName']?.toString(),
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      expectedSizeBytes: (map['expectedSizeBytes'] as num?)?.toInt() ?? -1,
      providerAuthority: map['providerAuthority']?.toString(),
      errorCode: map['code']?.toString(),
    );
  }
}

enum DriveRecoveryAction {
  retry,
  chooseAnotherLocation,
  shareBackup,
  saveLocally,
  importSharedCards,
  cancel,
}

class DriveBackupErrorInfo {
  final String title;
  final String message;
  final DriveRecoveryAction primaryAction;
  final DriveRecoveryAction secondaryAction;

  const DriveBackupErrorInfo({
    required this.title,
    required this.message,
    required this.primaryAction,
    this.secondaryAction = DriveRecoveryAction.cancel,
  });
}

class DriveBackupErrorMapper {
  static DriveBackupErrorInfo fromCode(String? code, {required bool isExport}) {
    switch (code) {
      case 'NO_PROVIDER':
        return DriveBackupErrorInfo(
          title: 'Google Drive not available',
          message: isExport
              ? 'No compatible document storage provider was found. You can use Share Backup to send your backup to Drive or save it locally.'
              : 'No compatible document picker was found. You can still restore from a local ZIP file.',
          primaryAction: isExport
              ? DriveRecoveryAction.shareBackup
              : DriveRecoveryAction.saveLocally,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      case 'PERMISSION_DENIED':
        return const DriveBackupErrorInfo(
          title: 'Access not permitted',
          message:
              'Simple AAC could not access the selected location. Choose another folder or try again.',
          primaryAction: DriveRecoveryAction.chooseAnotherLocation,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      case 'INSUFFICIENT_STORAGE':
        return const DriveBackupErrorInfo(
          title: 'Not enough phone storage',
          message:
              'Free some storage space on your phone before continuing.',
          primaryAction: DriveRecoveryAction.retry,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      case 'QUOTA_EXCEEDED':
        return const DriveBackupErrorInfo(
          title: 'Cloud storage is full',
          message:
              'Your selected storage account does not have enough free space. Choose another location or save locally.',
          primaryAction: DriveRecoveryAction.saveLocally,
          secondaryAction: DriveRecoveryAction.chooseAnotherLocation,
        );
      case 'NETWORK_UNAVAILABLE':
        return const DriveBackupErrorInfo(
          title: 'Internet connection needed',
          message:
              'Check your internet connection to access your cloud backup, or save a local backup instead.',
          primaryAction: DriveRecoveryAction.retry,
          secondaryAction: DriveRecoveryAction.saveLocally,
        );
      case 'INCOMPLETE_WRITE':
      case 'WRITE_FAILED':
        return DriveBackupErrorInfo(
          title: 'Could not save backup',
          message:
              'The backup file could not be written completely to the selected location.',
          primaryAction: DriveRecoveryAction.retry,
          secondaryAction: isExport
              ? DriveRecoveryAction.shareBackup
              : DriveRecoveryAction.cancel,
        );
      case 'PARTIAL_DOWNLOAD':
      case 'DOWNLOAD_FAILED':
        return const DriveBackupErrorInfo(
          title: 'Download did not finish',
          message:
              'The selected backup could not be downloaded completely. Check your connection and try again.',
          primaryAction: DriveRecoveryAction.retry,
          secondaryAction: DriveRecoveryAction.chooseAnotherLocation,
        );
      case 'FILE_TOO_LARGE':
        return const DriveBackupErrorInfo(
          title: 'Backup file is too large',
          message:
              'This file exceeds the 250 MB safety limit for mobile restore.',
          primaryAction: DriveRecoveryAction.chooseAnotherLocation,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      case 'WRONG_PACKAGE_TYPE':
        return const DriveBackupErrorInfo(
          title: 'Shared card package selected',
          message:
              'This is a shared card or folder package (.simpleaac.zip), not a full backup. Use Import Shared Cards instead so your existing board stays safe.',
          primaryAction: DriveRecoveryAction.importSharedCards,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      case 'CORRUPTED_BACKUP':
        return const DriveBackupErrorInfo(
          title: 'Backup file could not be read',
          message:
              'This file is not a valid Simple AAC backup or is damaged. Your current board has not been changed.',
          primaryAction: DriveRecoveryAction.chooseAnotherLocation,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      case 'SNAPSHOT_FAILED':
        return const DriveBackupErrorInfo(
          title: 'Safety backup could not be created',
          message:
              'Simple AAC could not create a pre-restore safety snapshot, so your current board was not replaced.',
          primaryAction: DriveRecoveryAction.retry,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      case 'BACKUP_CREATE_FAILED':
        return const DriveBackupErrorInfo(
          title: 'Could not prepare backup',
          message: 'Failed to create the backup archive. Please try again.',
          primaryAction: DriveRecoveryAction.retry,
          secondaryAction: DriveRecoveryAction.cancel,
        );
      default:
        return DriveBackupErrorInfo(
          title: isExport ? 'Export could not continue' : 'Restore could not continue',
          message: isExport
              ? 'Could not export to the selected location. You can retry or use Share Backup.'
              : 'Could not open the selected backup. Your current board has not been changed.',
          primaryAction: DriveRecoveryAction.retry,
          secondaryAction: isExport
              ? DriveRecoveryAction.shareBackup
              : DriveRecoveryAction.cancel,
        );
    }
  }
}

/// Lightweight user-initiated Google Drive & SAF document-provider backup helper.
/// Uses Android's native ACTION_CREATE_DOCUMENT and ACTION_OPEN_DOCUMENT via `aac_backup`.
class DriveBackupService {
  static const MethodChannel _channel = MethodChannel('aac_backup');
  static const String lastExportPrefKey = 'last_drive_backup_export_at';

  @visibleForTesting
  static bool? isSupportedPlatformOverride;

  @visibleForTesting
  static Future<DriveCreateResult> Function({
    required String filePath,
    required String suggestedName,
  })? createDocumentOverride;

  @visibleForTesting
  static Future<DriveOpenResult> Function()? openDocumentOverride;

  static bool get isSupportedPlatform =>
      isSupportedPlatformOverride ?? (!kIsWeb && Platform.isAndroid);

  static String formatBackupFilename([DateTime? now]) {
    final dt = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'SimpleAAC_Backup_${dt.year}-${two(dt.month)}-${two(dt.day)}_${two(dt.hour)}${two(dt.minute)}${two(dt.second)}.zip';
  }

  static Future<DriveCreateResult> createDocumentFromFile({
    required String filePath,
    required String suggestedName,
  }) async {
    if (createDocumentOverride != null) {
      return createDocumentOverride!(
        filePath: filePath,
        suggestedName: suggestedName,
      );
    }
    if (!isSupportedPlatform) {
      return const DriveCreateResult(status: DriveSafCreateStatus.noProvider);
    }
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
        'createDocumentFromFile',
        {
          'filePath': filePath,
          'suggestedName': suggestedName,
          'mimeType': 'application/zip',
        },
      );
      return DriveCreateResult.fromMap(raw ?? const {});
    } on PlatformException catch (e) {
      return DriveCreateResult(
        status: DriveSafCreateStatus.error,
        errorCode: e.code,
      );
    }
  }

  static Future<DriveOpenResult> openDocumentToTempFile() async {
    if (openDocumentOverride != null) {
      return openDocumentOverride!();
    }
    if (!isSupportedPlatform) {
      return const DriveOpenResult(status: DriveSafOpenStatus.noProvider);
    }
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
        'openDocumentToTempFile',
      );
      return DriveOpenResult.fromMap(raw ?? const {});
    } on PlatformException catch (e) {
      return DriveOpenResult(
        status: DriveSafOpenStatus.error,
        errorCode: e.code,
      );
    }
  }

  static Future<DateTime?> getLastExportTimestamp() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(lastExportPrefKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  static Future<void> recordLastExportTimestamp([DateTime? when]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      lastExportPrefKey,
      (when ?? DateTime.now()).toIso8601String(),
    );
  }
}
