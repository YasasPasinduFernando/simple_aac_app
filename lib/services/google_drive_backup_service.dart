import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CloudBackupMetadata {
  final String id;
  final String name;
  final int sizeBytes;
  final String md5Checksum;
  final DateTime? modifiedTime;
  final int cardCount;
  final int folderCount;

  const CloudBackupMetadata({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.md5Checksum,
    this.modifiedTime,
    this.cardCount = 0,
    this.folderCount = 0,
  });

  factory CloudBackupMetadata.fromMap(Map<dynamic, dynamic> map) {
    final rawTime =
        map['modifiedTime']?.toString() ?? map['createdTime']?.toString() ?? '';
    return CloudBackupMetadata(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'SimpleAAC_Backup.zip',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      md5Checksum: map['md5Checksum']?.toString() ?? '',
      modifiedTime: rawTime.isNotEmpty ? DateTime.tryParse(rawTime) : null,
      cardCount: (map['cardCount'] as num?)?.toInt() ?? 0,
      folderCount: (map['folderCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class DriveEnvironmentInfo {
  final bool hasGms;
  final bool isOnline;
  final int sdkInt;

  const DriveEnvironmentInfo({
    required this.hasGms,
    required this.isOnline,
    required this.sdkInt,
  });

  factory DriveEnvironmentInfo.fromMap(Map<dynamic, dynamic> map) {
    return DriveEnvironmentInfo(
      hasGms: map['hasGms'] as bool? ?? false,
      isOnline: map['isOnline'] as bool? ?? false,
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
    );
  }
}

class DriveTransferProgressEvent {
  final String type; // 'uploadProgress' or 'downloadProgress'
  final int bytesTransferred;
  final int totalBytes;

  const DriveTransferProgressEvent({
    required this.type,
    required this.bytesTransferred,
    required this.totalBytes,
  });

  double? get fraction =>
      totalBytes > 0 ? (bytesTransferred / totalBytes).clamp(0.0, 1.0) : null;
}

enum GoogleDriveErrorKind {
  noInternet,
  noGoogleAccount,
  gmsUnavailable,
  authDeniedOrExpired,
  oauthNotConfigured,
  insufficientCloudStorage,
  insufficientDeviceStorage,
  noBackupFound,
  uploadInterrupted,
  downloadInterrupted,
  invalidOrIncompatibleBackup,
  cancelled,
  unknown,
}

class GoogleDriveErrorInfo {
  final GoogleDriveErrorKind kind;
  final String title;
  final String message;
  final bool canRetry;
  final bool needsReauth;

  const GoogleDriveErrorInfo({
    required this.kind,
    required this.title,
    required this.message,
    this.canRetry = true,
    this.needsReauth = false,
  });
}

class GoogleDriveErrorMapper {
  static GoogleDriveErrorInfo fromCode(String? code) {
    switch (code) {
      case 'NETWORK_UNAVAILABLE':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.noInternet,
          title: 'Internet connection needed',
          message:
              'Connect to Wi-Fi or mobile data to back up or restore with Google Drive.',
        );
      case 'NO_ACCOUNT':
      case 'NO_ACCOUNT_PICKER':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.noGoogleAccount,
          title: 'No Google account selected',
          message:
              'Add or select a Google account in your phone settings to continue.',
        );
      case 'GMS_UNAVAILABLE':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.gmsUnavailable,
          title: 'Google Play Services unavailable',
          message:
              'Google Play Services is required for Google Drive backup. Local backup and Nearby Sharing still work offline.',
          canRetry: false,
        );
      case 'AUTH_EXPIRED':
      case 'AUTH_DENIED':
      case 'AUTH_FAILED':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.authDeniedOrExpired,
          title: 'Google authorization needed',
          message:
              'Please reconnect and allow Simple AAC to store backups in its private Google Drive app folder.',
          needsReauth: true,
        );
      case 'OAUTH_NOT_CONFIGURED':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.oauthNotConfigured,
          title: 'Google Drive sign-in not configured',
          message:
              'This build needs a matching Android OAuth client and Drive API configuration in Google Cloud Console before connecting.',
          canRetry: false,
        );
      case 'INSUFFICIENT_CLOUD_STORAGE':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.insufficientCloudStorage,
          title: 'Google Drive storage is full',
          message:
              'Free space in your Google Drive account or use local backup instead.',
        );
      case 'INSUFFICIENT_DEVICE_STORAGE':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.insufficientDeviceStorage,
          title: 'Not enough phone storage',
          message:
              'Free some storage space on this phone before downloading the backup.',
        );
      case 'NO_BACKUP_FOUND':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.noBackupFound,
          title: 'No backup found',
          message:
              'No Simple AAC backup was found in this Google account.',
          canRetry: false,
        );
      case 'UPLOAD_VERIFICATION_FAILED':
      case 'TRANSFER_INTERRUPTED':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.uploadInterrupted,
          title: 'Transfer interrupted',
          message:
              'The transfer did not finish cleanly. Your previous verified backup was kept safe.',
        );
      case 'DOWNLOAD_INTERRUPTED':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.downloadInterrupted,
          title: 'Download interrupted',
          message:
              'The backup download was interrupted before completion. Your current board has not been changed.',
        );
      case 'CORRUPTED_BACKUP':
      case 'FILE_TOO_LARGE':
      case 'WRONG_PACKAGE_TYPE':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.invalidOrIncompatibleBackup,
          title: 'Invalid or incompatible backup',
          message:
              'This backup file could not be verified or is not compatible. Your current board has not been changed.',
          canRetry: false,
        );
      case 'CANCELLED':
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.cancelled,
          title: 'Cancelled',
          message: 'The operation was cancelled.',
          canRetry: false,
        );
      default:
        return const GoogleDriveErrorInfo(
          kind: GoogleDriveErrorKind.unknown,
          title: 'Google Drive could not continue',
          message:
              'Please check your internet connection and Google account, then try again.',
        );
    }
  }
}

class GoogleDriveBackupService {
  static const MethodChannel _channel = MethodChannel('aac_drive');
  static const EventChannel _events = EventChannel('aac_drive_events');

  static const String _prefConnectedEmail = 'gdrive_connected_email';
  static const String _prefLastBackupPrefix = 'gdrive_last_backup_';

  @visibleForTesting
  static bool? isSupportedPlatformOverride;

  @visibleForTesting
  static Future<DriveEnvironmentInfo> Function()? checkEnvironmentOverride;

  @visibleForTesting
  static Stream<DriveTransferProgressEvent>? progressStreamOverride;

  static bool get isSupportedPlatform =>
      isSupportedPlatformOverride ?? (!kIsWeb && Platform.isAndroid);

  static String formatBackupFilename([DateTime? now]) {
    final dt = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'SimpleAAC_Backup_${dt.year}-${two(dt.month)}-${two(dt.day)}_${two(dt.hour)}${two(dt.minute)}${two(dt.second)}.zip';
  }

  static Stream<DriveTransferProgressEvent> get progressEvents {
    if (progressStreamOverride != null) return progressStreamOverride!;
    if (!isSupportedPlatform) return const Stream.empty();
    return _events.receiveBroadcastStream().map((raw) {
      final m = Map<String, dynamic>.from(raw as Map);
      return DriveTransferProgressEvent(
        type: m['type']?.toString() ?? '',
        bytesTransferred: (m['bytesTransferred'] as num?)?.toInt() ?? 0,
        totalBytes: (m['totalBytes'] as num?)?.toInt() ?? 0,
      );
    });
  }

  static Future<DriveEnvironmentInfo> checkEnvironment() async {
    if (checkEnvironmentOverride != null) {
      return checkEnvironmentOverride!();
    }
    if (!isSupportedPlatform) {
      return const DriveEnvironmentInfo(
        hasGms: false,
        isOnline: false,
        sdkInt: 0,
      );
    }
    final raw = await _channel.invokeMapMethod<dynamic, dynamic>('checkEnvironment');
    return DriveEnvironmentInfo.fromMap(raw ?? const {});
  }

  static Future<({String? email, String? errorCode, bool cancelled})>
      chooseGoogleAccount() async {
    if (!isSupportedPlatform) {
      return (email: null, errorCode: 'GMS_UNAVAILABLE', cancelled: false);
    }
    final raw =
        await _channel.invokeMapMethod<dynamic, dynamic>('chooseGoogleAccount');
    final map = raw ?? const {};
    final status = map['status']?.toString();
    if (status == 'selected') {
      return (
        email: map['email']?.toString(),
        errorCode: null,
        cancelled: false,
      );
    }
    if (status == 'cancelled') {
      return (email: null, errorCode: null, cancelled: true);
    }
    return (
      email: null,
      errorCode: map['code']?.toString() ?? 'ACCOUNT_PICKER_FAILED',
      cancelled: false,
    );
  }

  static Future<({bool authorized, String? errorCode, bool cancelled})>
      authorizeDriveAppData(String email) async {
    if (!isSupportedPlatform) {
      return (authorized: false, errorCode: 'GMS_UNAVAILABLE', cancelled: false);
    }
    final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
      'authorizeDriveAppData',
      {'email': email},
    );
    final map = raw ?? const {};
    final status = map['status']?.toString();
    if (status == 'authorized') {
      return (authorized: true, errorCode: null, cancelled: false);
    }
    if (status == 'cancelled') {
      return (authorized: false, errorCode: null, cancelled: true);
    }
    return (
      authorized: false,
      errorCode: map['code']?.toString() ?? 'AUTH_FAILED',
      cancelled: false,
    );
  }

  static Future<void> disconnectAccount(String email) async {
    if (isSupportedPlatform && email.isNotEmpty) {
      try {
        await _channel.invokeMethod('disconnectAccount', {'email': email});
      } catch (_) {}
    }
    await setConnectedEmail(null);
  }

  static Future<({List<CloudBackupMetadata> files, String? errorCode})>
      listCloudBackups(String email) async {
    if (!isSupportedPlatform) {
      return (files: const <CloudBackupMetadata>[], errorCode: 'GMS_UNAVAILABLE');
    }
    final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
      'listCloudBackups',
      {'email': email},
    );
    final map = raw ?? const {};
    if (map['status'] != 'ok') {
      return (
        files: const <CloudBackupMetadata>[],
        errorCode: map['code']?.toString() ?? 'TRANSFER_INTERRUPTED',
      );
    }
    final list = (map['files'] as List?)
            ?.whereType<Map>()
            .map(CloudBackupMetadata.fromMap)
            .toList() ??
        const <CloudBackupMetadata>[];
    return (files: list, errorCode: null);
  }

  static Future<({CloudBackupMetadata? uploaded, String? errorCode, bool cancelled})>
      uploadBackup({
    required String email,
    required String filePath,
    required String fileName,
    required int cardCount,
    required int folderCount,
  }) async {
    if (!isSupportedPlatform) {
      return (uploaded: null, errorCode: 'GMS_UNAVAILABLE', cancelled: false);
    }
    final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
      'uploadBackup',
      {
        'email': email,
        'filePath': filePath,
        'fileName': fileName,
        'cardCount': cardCount,
        'folderCount': folderCount,
      },
    );
    final map = raw ?? const {};
    final status = map['status']?.toString();
    if (status == 'uploaded') {
      final meta = CloudBackupMetadata.fromMap(map);
      await saveLastBackupInfo(email, meta);
      return (uploaded: meta, errorCode: null, cancelled: false);
    }
    if (status == 'cancelled') {
      return (uploaded: null, errorCode: null, cancelled: true);
    }
    return (
      uploaded: null,
      errorCode: map['code']?.toString() ?? 'TRANSFER_INTERRUPTED',
      cancelled: false,
    );
  }

  static Future<({File? file, String? errorCode, bool cancelled})> downloadBackup({
    required String email,
    required CloudBackupMetadata backup,
  }) async {
    if (!isSupportedPlatform) {
      return (file: null, errorCode: 'GMS_UNAVAILABLE', cancelled: false);
    }
    final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
      'downloadBackup',
      {
        'email': email,
        'fileId': backup.id,
        'expectedSizeBytes': backup.sizeBytes,
        'expectedMd5': backup.md5Checksum,
      },
    );
    final map = raw ?? const {};
    final status = map['status']?.toString();
    if (status == 'downloaded') {
      final path = map['filePath']?.toString();
      if (path != null && path.isNotEmpty) {
        return (file: File(path), errorCode: null, cancelled: false);
      }
    }
    if (status == 'cancelled') {
      return (file: null, errorCode: null, cancelled: true);
    }
    return (
      file: null,
      errorCode: map['code']?.toString() ?? 'DOWNLOAD_INTERRUPTED',
      cancelled: false,
    );
  }

  static Future<void> cancelActiveTransfer() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod('cancelActiveTransfer');
    } catch (_) {}
  }

  static Future<String?> getConnectedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_prefConnectedEmail);
    return (v == null || v.isEmpty) ? null : v;
  }

  static Future<void> setConnectedEmail(String? email) async {
    final prefs = await SharedPreferences.getInstance();
    if (email == null || email.isEmpty) {
      await prefs.remove(_prefConnectedEmail);
    } else {
      await prefs.setString(_prefConnectedEmail, email);
    }
  }

  static String _acctKey(String email) =>
      '$_prefLastBackupPrefix${email.toLowerCase().trim()}';

  static Future<({DateTime? time, int? sizeBytes})> getLastBackupInfo(
      String email) async {
    final prefs = await SharedPreferences.getInstance();
    final timeRaw = prefs.getString('${_acctKey(email)}_time');
    final size = prefs.getInt('${_acctKey(email)}_size');
    return (
      time: timeRaw != null ? DateTime.tryParse(timeRaw) : null,
      sizeBytes: size,
    );
  }

  static Future<void> saveLastBackupInfo(
      String email, CloudBackupMetadata meta) async {
    final prefs = await SharedPreferences.getInstance();
    final time = meta.modifiedTime ?? DateTime.now();
    await prefs.setString('${_acctKey(email)}_time', time.toIso8601String());
    await prefs.setInt('${_acctKey(email)}_size', meta.sizeBytes);
  }
}
