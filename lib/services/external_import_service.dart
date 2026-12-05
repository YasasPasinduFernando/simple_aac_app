import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/aac_card_model.dart';
import 'backup_service.dart';
import 'card_package_service.dart';

class ExternalImportRequest {
  final String operationId;
  final String? stagedPath;
  final String displayName;
  final String? mimeType;
  final int sizeBytes;
  final String? action;
  final String? errorCode;

  const ExternalImportRequest({
    required this.operationId,
    required this.stagedPath,
    required this.displayName,
    this.mimeType,
    required this.sizeBytes,
    this.action,
    this.errorCode,
  });

  factory ExternalImportRequest.fromMap(Map<dynamic, dynamic> map) {
    return ExternalImportRequest(
      operationId: (map['operationId'] ?? '').toString(),
      stagedPath: map['stagedPath']?.toString(),
      displayName: (map['displayName'] ?? 'shared_package.zip').toString(),
      mimeType: map['mimeType']?.toString(),
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      action: map['action']?.toString(),
      errorCode: map['errorCode']?.toString(),
    );
  }
}

enum ExternalArchiveKind {
  cardPackage,
  fullBackup,
  invalid,
}

class ExternalImportInspection {
  final ExternalArchiveKind kind;
  final CardPackagePreview? cardPreview;
  final BackupPreviewInfo? backupPreview;
  final DateTime? backupCreatedAt;
  final String? errorCode;

  const ExternalImportInspection({
    required this.kind,
    this.cardPreview,
    this.backupPreview,
    this.backupCreatedAt,
    this.errorCode,
  });
}

/// Coordinates Android Open With / Share intents, deduplication, concurrency,
/// and strict archive validation before routing to CardPackageService or BackupService.
class ExternalImportService {
  static const MethodChannel _channel = MethodChannel('aac_external_import');
  static const int maxEntryCount = 5000;
  static const int maxCardCompressedBytes = 100 * 1024 * 1024;
  static const int maxBackupCompressedBytes = 150 * 1024 * 1024;
  static const int maxBackupUncompressedBytes = 512 * 1024 * 1024;
  static const double maxCompressionRatio = 100.0;

  static final Set<String> _processedOperationIds = <String>{};
  static bool _isOperationActive = false;

  static bool get isOperationActive => _isOperationActive;

  static bool tryBeginOperation(String operationId) {
    if (_isOperationActive) return false;
    if (operationId.isNotEmpty && _processedOperationIds.contains(operationId)) {
      return false;
    }
    _isOperationActive = true;
    if (operationId.isNotEmpty) {
      _processedOperationIds.add(operationId);
    }
    return true;
  }

  static void endOperation() {
    _isOperationActive = false;
  }

  @visibleForTesting
  static void resetStateForTesting() {
    _isOperationActive = false;
    _processedOperationIds.clear();
  }

  static void registerWarmStartHandler(
    void Function(ExternalImportRequest request) onRequest,
  ) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onExternalImport' && call.arguments is Map) {
        final req = ExternalImportRequest.fromMap(
          call.arguments as Map<dynamic, dynamic>,
        );
        onRequest(req);
      }
    });
  }

  static Future<ExternalImportRequest?> getPendingImport() async {
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>('getPendingImport');
      if (raw == null) return null;
      return ExternalImportRequest.fromMap(raw);
    } on MissingPluginException catch (e) {
      debugPrint('[ExternalImportService] getPendingImport missing plugin: ${e.message}');
      return null;
    } on PlatformException catch (e) {
      debugPrint('[ExternalImportService] getPendingImport platform error: ${e.code}');
      return null;
    } catch (e) {
      debugPrint('[ExternalImportService] getPendingImport unexpected error: $e');
      return null;
    }
  }

  static Future<void> acknowledgeImport(String operationId) async {
    if (operationId.isEmpty) return;
    try {
      await _channel.invokeMethod<bool>('acknowledgeImport', {
        'operationId': operationId,
      });
    } on PlatformException catch (e) {
      debugPrint('[ExternalImportService] acknowledgeImport platform error: ${e.code}');
    } catch (e) {
      debugPrint('[ExternalImportService] acknowledgeImport error: $e');
    }
  }

  /// Opens the native Android SAF picker (`ACTION_OPEN_DOCUMENT`), validates
  /// size and 4-byte ZIP signature on a background thread before copying, and
  /// streams valid archives into private cache.
  static Future<
      ({
        bool cancelled,
        String? stagedPath,
        String displayName,
        String? errorCode,
      })> pickAndStageArchiveFile({required int maxBytes}) async {
    final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'pickAndStageArchiveFile',
      {'maxBytes': maxBytes},
    );
    if (res == null || res['cancelled'] == true) {
      return (
        cancelled: true,
        stagedPath: null,
        displayName: '',
        errorCode: null,
      );
    }
    return (
      cancelled: false,
      stagedPath: res['stagedPath']?.toString(),
      displayName: (res['displayName'] ?? 'shared_package.zip').toString(),
      errorCode: res['errorCode']?.toString(),
    );
  }

  static Future<void> cleanupStagedFile(String? stagedPath) async {
    if (stagedPath == null || stagedPath.isEmpty) return;
    try {
      await _channel.invokeMethod<bool>('cleanupStagedFile', {
        'stagedPath': stagedPath,
      });
    } catch (_) {
      try {
        final f = File(stagedPath);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (_) {}
    }
  }

  /// Validates archive safety headers via streaming before loading or mutating
  /// any app data, then classifies as card package, full backup, or invalid.
  static Future<ExternalImportInspection> inspectStagedFile({
    required File stagedFile,
    required String displayName,
    required List<AACCard> currentCards,
    CardPackageCancellationToken? cancellationToken,
  }) async {
    if (!await stagedFile.exists()) {
      return const ExternalImportInspection(
        kind: ExternalArchiveKind.invalid,
        errorCode: 'FILE_UNAVAILABLE',
      );
    }

    final fileLen = await stagedFile.length();
    if (fileLen <= 0) {
      return const ExternalImportInspection(
        kind: ExternalArchiveKind.invalid,
        errorCode: 'INCOMPLETE_OR_READ_FAILED',
      );
    }
    if (fileLen > maxBackupCompressedBytes) {
      return const ExternalImportInspection(
        kind: ExternalArchiveKind.invalid,
        errorCode: 'FILE_TOO_LARGE',
      );
    }

    final scan = await _scanZipStructure(stagedFile, fileLen);
    if (scan.errorCode != null) {
      return ExternalImportInspection(
        kind: ExternalArchiveKind.invalid,
        errorCode: scan.errorCode,
      );
    }

    if (scan.hasCardPackageManifest) {
      if (fileLen > maxCardCompressedBytes) {
        return const ExternalImportInspection(
          kind: ExternalArchiveKind.invalid,
          errorCode: 'FILE_TOO_LARGE',
        );
      }
      try {
        final preview = await CardPackageService.stageAndInspectPackage(
          sourceFile: stagedFile,
          currentCards: currentCards,
          displayName: displayName,
          cancellationToken: cancellationToken,
        );
        return ExternalImportInspection(
          kind: ExternalArchiveKind.cardPackage,
          cardPreview: preview,
        );
      } on CardPackageException catch (e) {
        return ExternalImportInspection(
          kind: ExternalArchiveKind.invalid,
          errorCode: _mapCardPackageError(e.message),
        );
      } catch (_) {
        return const ExternalImportInspection(
          kind: ExternalArchiveKind.invalid,
          errorCode: 'CORRUPTED_ARCHIVE',
        );
      }
    }

    if (scan.hasFullBackupCardsJson) {
      try {
        final backupInfo = await BackupService.inspectBackupZipFile(stagedFile);
        if (!backupInfo.isValid) {
          return ExternalImportInspection(
            kind: ExternalArchiveKind.invalid,
            errorCode: _mapBackupError(backupInfo.errorMessage),
          );
        }
        return ExternalImportInspection(
          kind: ExternalArchiveKind.fullBackup,
          backupPreview: backupInfo,
          backupCreatedAt: _parseBackupTimestamp(displayName),
        );
      } catch (_) {
        return const ExternalImportInspection(
          kind: ExternalArchiveKind.invalid,
          errorCode: 'CORRUPTED_ARCHIVE',
        );
      }
    }

    return const ExternalImportInspection(
      kind: ExternalArchiveKind.invalid,
      errorCode: 'NOT_SIMPLE_AAC_FILE',
    );
  }

  static Future<
      ({
        bool hasCardPackageManifest,
        bool hasFullBackupCardsJson,
        String? errorCode,
      })> _scanZipStructure(File stagedFile, int compressedBytes) async {
    if (!await CardPackageService.hasValidZipHeader(stagedFile)) {
      return (
        hasCardPackageManifest: false,
        hasFullBackupCardsJson: false,
        errorCode: 'CORRUPTED_ARCHIVE',
      );
    }
    final path = stagedFile.path;
    return Isolate.run(() => _scanZipStructureInIsolate(path, compressedBytes));
  }

  static ({
    bool hasCardPackageManifest,
    bool hasFullBackupCardsJson,
    String? errorCode,
  }) _scanZipStructureInIsolate(String path, int compressedBytes) {
    final input = InputFileStream(path);
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeBuffer(input);
      } catch (_) {
        return (
          hasCardPackageManifest: false,
          hasFullBackupCardsJson: false,
          errorCode: 'CORRUPTED_ARCHIVE',
        );
      }

      if (archive.isEmpty) {
        return (
          hasCardPackageManifest: false,
          hasFullBackupCardsJson: false,
          errorCode: 'CORRUPTED_ARCHIVE',
        );
      }
      if (archive.length > maxEntryCount) {
        return (
          hasCardPackageManifest: false,
          hasFullBackupCardsJson: false,
          errorCode: 'UNSAFE_ARCHIVE',
        );
      }

      final seenEntries = <String>{};
      var totalDeclaredUncompressed = 0;
      var hasManifest = false;
      var hasCardsJson = false;

      for (final entry in archive) {
        if (entry.isSymbolicLink) {
          return (
            hasCardPackageManifest: false,
            hasFullBackupCardsJson: false,
            errorCode: 'UNSAFE_ARCHIVE',
          );
        }
        final rawName = entry.name.replaceAll('\\', '/');
        if (rawName.isEmpty ||
            rawName.startsWith('/') ||
            rawName.contains(':') ||
            rawName.split('/').any((seg) => seg == '..')) {
          return (
            hasCardPackageManifest: false,
            hasFullBackupCardsJson: false,
            errorCode: 'UNSAFE_ARCHIVE',
          );
        }
        if (!seenEntries.add(rawName)) {
          return (
            hasCardPackageManifest: false,
            hasFullBackupCardsJson: false,
            errorCode: 'UNSAFE_ARCHIVE',
          );
        }

        if (entry.isFile) {
          if (entry.size < 0 ||
              totalDeclaredUncompressed + entry.size > maxBackupUncompressedBytes) {
            return (
              hasCardPackageManifest: false,
              hasFullBackupCardsJson: false,
              errorCode: 'UNSAFE_EXPANSION',
            );
          }
          totalDeclaredUncompressed += entry.size;
          if (compressedBytes > 0 &&
              (totalDeclaredUncompressed / compressedBytes) > maxCompressionRatio) {
            return (
              hasCardPackageManifest: false,
              hasFullBackupCardsJson: false,
              errorCode: 'UNSAFE_EXPANSION',
            );
          }
          if (rawName == 'manifest.json') {
            hasManifest = true;
          } else if (rawName == 'cards.json' || rawName == 'AAC_Backup/cards.json') {
            hasCardsJson = true;
          }
        }
      }

      return (
        hasCardPackageManifest: hasManifest,
        hasFullBackupCardsJson: hasCardsJson,
        errorCode: null,
      );
    } finally {
      input.closeSync();
    }
  }

  static String _mapCardPackageError(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('newer version') || lower.contains('version')) {
      return 'UNSUPPORTED_VERSION';
    }
    if (lower.contains('size limit') ||
        lower.contains('250 mb') ||
        lower.contains('50 mb') ||
        lower.contains('compression ratio')) {
      return 'UNSAFE_EXPANSION';
    }
    if (lower.contains('traversal') ||
        lower.contains('symbolic') ||
        lower.contains('duplicate entry') ||
        lower.contains('unexpected file') ||
        lower.contains('checksum') ||
        lower.contains('escapes')) {
      return 'UNSAFE_ARCHIVE';
    }
    if (lower.contains('not a valid simple aac') ||
        lower.contains('manifest') ||
        lower.contains('no cards')) {
      return 'NOT_SIMPLE_AAC_FILE';
    }
    if (lower.contains('cancelled')) {
      return 'CAREGIVER_CANCELLED';
    }
    return 'CORRUPTED_ARCHIVE';
  }

  static String _mapBackupError(String? msg) {
    final lower = (msg ?? '').toLowerCase();
    if (lower.contains('corrupted')) return 'CORRUPTED_ARCHIVE';
    if (lower.contains('not found')) return 'NOT_SIMPLE_AAC_FILE';
    return 'NOT_SIMPLE_AAC_FILE';
  }

  static DateTime? _parseBackupTimestamp(String name) {
    final match = RegExp(r'(\d{4})-(\d{2})-(\d{2})_(\d{2})(\d{2})(\d{2})')
        .firstMatch(name);
    if (match == null) return null;
    try {
      return DateTime(
        int.parse(match.group(1)!),
        int.parse(match.group(2)!),
        int.parse(match.group(3)!),
        int.parse(match.group(4)!),
        int.parse(match.group(5)!),
        int.parse(match.group(6)!),
      );
    } catch (_) {
      return null;
    }
  }
}
