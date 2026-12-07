import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img_pkg;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/aac_card_model.dart';
import '../utils/app_version.dart';
import 'card_storage_service.dart';
import 'recycle_bin_service.dart';
import 'starter_pack_service.dart';

enum DuplicatePolicy {
  skipDuplicates,
  importAsCopy,
}

enum ImportDestinationMode {
  managedImports,
  separateFolder,
  homeRoot,
  existingFolder,
}

class CardPackageCancellationToken {
  bool _isCancelled = false;
  bool get isCancelled => _isCancelled;
  void cancel() => _isCancelled = true;
}

enum CardPackageErrorCode {
  unsupportedFormat,
  fullBackupWrongRoute,
  corruptedArchive,
  fileTooLarge,
  emptyFile,
  fileUnavailable,
  cancelled,
  invalidPackage,
}

class CardPackageException implements Exception {
  final String message;
  final CardPackageErrorCode code;
  const CardPackageException(
    this.message, {
    this.code = CardPackageErrorCode.invalidPackage,
  });

  @override
  String toString() => 'CardPackageException: $message';
}

class CardPackageExportResult {
  final File packageFile;
  final String packageId;
  final int rootItemCount;
  final int totalCardCount;
  final int totalFolderCount;
  final int mediaCount;
  final int sizeBytes;

  const CardPackageExportResult({
    required this.packageFile,
    required this.packageId,
    required this.rootItemCount,
    required this.totalCardCount,
    required this.totalFolderCount,
    required this.mediaCount,
    required this.sizeBytes,
  });
}

class CardPackagePreview {
  final String packageName;
  final String packageId;
  final int formatVersion;
  final int rootItemCount;
  final int totalCardCount;
  final int totalFolderCount;
  final int mediaCount;
  final int estimatedBytes;
  final int duplicateCount;
  final int newCardCount;
  final List<AACCard> rootCards;
  final String stagingDirPath;
  final Map<String, String> assetFallbacks;
  final Map<String, String> assetHashes;
  final Map<String, String> mediaChecksums;

  const CardPackagePreview({
    required this.packageName,
    required this.packageId,
    required this.formatVersion,
    required this.rootItemCount,
    required this.totalCardCount,
    required this.totalFolderCount,
    required this.mediaCount,
    required this.estimatedBytes,
    required this.duplicateCount,
    required this.newCardCount,
    required this.rootCards,
    required this.stagingDirPath,
    required this.assetFallbacks,
    required this.assetHashes,
    required this.mediaChecksums,
  });

  bool get isSingleStandaloneCard =>
      rootItemCount == 1 &&
      rootCards.isNotEmpty &&
      !rootCards.first.isFolder &&
      rootCards.first.subCards.isEmpty;

  Future<void> disposeStaging() async {
    final dir = Directory(stagingDirPath);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}

class CardPackageImportResult {
  final int importedRootCount;
  final int importedTotalCardCount;
  final int importedFolderCount;
  final int skippedDuplicateCount;
  final int copiedMediaCount;
  final List<String> newlyAddedRootIds;
  final String? createdWrapperFolderId;

  const CardPackageImportResult({
    required this.importedRootCount,
    required this.importedTotalCardCount,
    required this.importedFolderCount,
    required this.skippedDuplicateCount,
    required this.copiedMediaCount,
    required this.newlyAddedRootIds,
    this.createdWrapperFolderId,
  });
}

/// Isolated service for exporting and safely importing portable `.simpleaac.zip`
/// communication card and folder packages without affecting global settings or full backups.
class CardPackageService {
  static const String packageType = 'aac_card_package';
  static const int formatVersion = 1;
  static const int maxSupportedFormatVersion = 1;
  static const String fileExtension = '.simpleaac.zip';
  static const String saccFileExtension = '.sacc';
  static const String managedImportsFolderId = 'simpleaac.managed.imports.v1';
  static String get appVersion => AppVersion.fullVersion;
  static const String _journalFileName = 'aac_import_journal.json';

  // Practical bounded limits for low-memory Android devices
  static const int maxCompressedBytes = 100 * 1024 * 1024; // 100 MB
  static const int maxUncompressedBytes = 250 * 1024 * 1024; // 250 MB
  static const int maxSingleEntryBytes = 50 * 1024 * 1024; // 50 MB
  static const int maxCardsJsonBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxEntryCount = 5000;
  static const int maxCompressionRatio = 100;
  static const int maxCardCount = 2000;
  static const int maxFolderDepth = 10;
  static const int maxImageDimension = 8192;

  static const Set<String> _allowedImageExtensions = {
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.gif',
  };
  static const Set<String> _allowedVoiceExtensions = {
    '.m4a',
    '.mp3',
    '.wav',
    '.aac',
    '.ogg',
  };

  @visibleForTesting
  static bool simulateFailureBeforeCommit = false;

  @visibleForTesting
  static bool simulateProcessDeathAfterMediaCopy = false;

  static bool _isCommitInProgress = false;
  static int _idCounter = 0;

  static Future<Directory> _resolveDocsDir() async {
    final imagesDir = await CardStorageService.mediaDirectory('images');
    return imagesDir.parent.parent;
  }

  static Future<String> _sha256File(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  static String _sha256Bytes(List<int> bytes) {
    return sha256.convert(bytes).toString();
  }

  static String _basename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final parts = normalized.split('/');
    return parts.isEmpty ? path : parts.last;
  }

  static String _extensionLower(String path, {String fallback = ''}) {
    final base = _basename(path);
    final dot = base.lastIndexOf('.');
    if (dot == -1 || dot == base.length - 1) return fallback;
    return base.substring(dot).toLowerCase();
  }

  static String _sanitizeFileBaseName(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-\s]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? 'SharedCards' : cleaned;
  }

  static int _countFolders(List<AACCard> cards) {
    var count = 0;
    for (final card in cards) {
      if (card.isFolder || card.subCards.isNotEmpty) {
        count++;
      }
      count += _countFolders(card.subCards);
    }
    return count;
  }

  static int _maxDepthOf(List<AACCard> cards, {int currentDepth = 1}) {
    if (cards.isEmpty) return currentDepth - 1;
    var maxDepth = currentDepth;
    for (final card in cards) {
      if (card.subCards.isNotEmpty) {
        final childDepth =
            _maxDepthOf(card.subCards, currentDepth: currentDepth + 1);
        if (childDepth > maxDepth) maxDepth = childDepth;
      }
    }
    return maxDepth;
  }

  static Future<ByteData?> _defaultAssetLoader(String assetPath) async {
    try {
      return await rootBundle.load(assetPath);
    } catch (_) {
      return null;
    }
  }

  /// Recovers from an interrupted import if Android terminated the process mid-commit.
  /// - Deletes orphaned media files staged by an incomplete import.
  /// - Repairs missing visibility entries if `aac_cards_v1.json` was saved before preferences.
  static Future<void> recoverInterruptedImportIfAny({
    List<AACCard>? currentCards,
  }) async {
    try {
      final docsDir = await _resolveDocsDir();
      final journalFile = File('${docsDir.path}/$_journalFileName');
      if (!await journalFile.exists()) return;

      final decoded = jsonDecode(await journalFile.readAsString());
      if (decoded is Map) {
        final cards = currentCards ?? await CardStorageService.loadCards();
        final activeMedia = <String>{};
        final activeIds = _collectAllIds(cards);
        void collectMedia(AACCard c) {
          if (c.imagePath != null) activeMedia.add(c.imagePath!.replaceAll('\\', '/'));
          if (c.voicePath != null) activeMedia.add(c.voicePath!.replaceAll('\\', '/'));
          for (final sub in c.subCards) {
            collectMedia(sub);
          }
        }
        for (final c in cards) {
          collectMedia(c);
        }

        final pendingMedia = decoded['pendingMediaPaths'];
        if (pendingMedia is List) {
          for (final p in pendingMedia) {
            final pathStr = p.toString();
            if (!activeMedia.contains(pathStr.replaceAll('\\', '/'))) {
              final f = File(pathStr);
              if (await f.exists()) {
                await f.delete();
              }
            }
          }
        }

        final pendingVis = decoded['pendingVisibleAdditions'];
        if (pendingVis is Map && pendingVis.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          final rawVis = prefs.getString('visibleCardIdsByParent');
          if (rawVis != null && rawVis.isNotEmpty) {
            final visMap = (jsonDecode(rawVis) as Map).map(
              (k, v) => MapEntry(
                k.toString(),
                (v as List).map((e) => e.toString()).toSet(),
              ),
            );
            var changed = false;
            for (final entry in pendingVis.entries) {
              final parentKey = entry.key.toString();
              if (visMap.containsKey(parentKey) && entry.value is List) {
                for (final id in (entry.value as List)) {
                  final idStr = id.toString();
                  if (activeIds.contains(idStr) &&
                      visMap[parentKey]!.add(idStr)) {
                    changed = true;
                  }
                }
              }
            }
            if (changed) {
              await prefs.setString(
                'visibleCardIdsByParent',
                jsonEncode(visMap.map((k, v) => MapEntry(k, v.toList()))),
              );
            }
          }
        }
      }

      await journalFile.delete();
    } catch (e) {
      debugPrint('[CardPackageService] Journal recovery warning: $e');
    }
  }

  /// Exports one or more cards/folders into a portable `.simpleaac.zip` package.
  /// Contains ONLY the selected card/folder hierarchy and referenced media/fallbacks.
  /// Never includes global settings, Caregiver PIN, Recycle Bin, or unrelated cards.
  static Future<CardPackageExportResult> exportCardsToFile({
    required List<AACCard> itemsToExport,
    Directory? outputDir,
    String? packageName,
    Future<ByteData?> Function(String assetPath)? assetLoader,
    CardPackageCancellationToken? cancellationToken,
  }) async {
    if (itemsToExport.isEmpty) {
      throw const CardPackageException('No cards selected to export.');
    }

    final totalCards = CardStorageService.countCards(itemsToExport);
    if (totalCards > maxCardCount) {
      throw const CardPackageException(
        'Selection exceeds the maximum 2,000 cards per package.',
      );
    }
    final depth = _maxDepthOf(itemsToExport);
    if (depth > maxFolderDepth) {
      throw const CardPackageException(
        'Selected folder exceeds the maximum 10 nesting levels.',
      );
    }

    final resolvedOutDir = outputDir ?? await getTemporaryDirectory();
    if (!await resolvedOutDir.exists()) {
      await resolvedOutDir.create(recursive: true);
    }

    final baseLabel = packageName ??
        (itemsToExport.length == 1
            ? itemsToExport.first.label
            : 'Shared_Cards_${itemsToExport.length}');
    final safeBase = _sanitizeFileBaseName(baseLabel);
    final outFile = File('${resolvedOutDir.path}/$safeBase$fileExtension');

    final stagingDir = await Directory.systemTemp.createTemp('aac_pkg_export_');
    final packageDir = Directory('${stagingDir.path}/package');
    final mediaDir = Directory('${packageDir.path}/media');
    final assetFallbackDir = Directory('${packageDir.path}/assets_fallback');
    await mediaDir.create(recursive: true);
    await assetFallbackDir.create(recursive: true);

    try {
      final Map<String, String> copiedMediaBySource = {};
      final Map<String, Map<String, dynamic>> mediaChecksums = {};
      final Map<String, String> assetFallbacks = {};
      final Map<String, String> assetHashes = {};
      var totalUncompressedBytes = 0;

      Future<String> uniqueStagedPath({
        required String basePrefix,
        required String hash,
        required String ext,
        required String subFolder,
      }) async {
        var rel = 'package/$subFolder/${basePrefix}_${hash.substring(0, 16)}$ext';
        var counter = 1;
        while (mediaChecksums.containsKey(rel) &&
            mediaChecksums[rel]!['sha256'] != hash) {
          rel =
              'package/$subFolder/${basePrefix}_${hash.substring(0, 16)}_${counter++}$ext';
        }
        return rel;
      }

      Future<String?> stageMedia(String? sourcePath, {required bool isVoice}) async {
        if (sourcePath == null || sourcePath.trim().isEmpty) return null;
        final trimmed = sourcePath.trim();

        if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
          return null;
        }

        if (trimmed.startsWith('assets/')) {
          if (!assetFallbacks.containsKey(trimmed)) {
            try {
              final loader = assetLoader ?? _defaultAssetLoader;
              final byteData = await loader(trimmed);
              if (byteData != null) {
                final bytes = byteData.buffer.asUint8List(
                  byteData.offsetInBytes,
                  byteData.lengthInBytes,
                );
                final hash = _sha256Bytes(bytes);
                final ext = _extensionLower(trimmed, fallback: '.webp');
                final fallbackRel = await uniqueStagedPath(
                  basePrefix: 'asset',
                  hash: hash,
                  ext: ext,
                  subFolder: 'assets_fallback',
                );
                final dest = File('${stagingDir.path}/$fallbackRel');
                await dest.writeAsBytes(bytes, flush: true);
                assetFallbacks[trimmed] = fallbackRel;
                assetHashes[trimmed] = hash;
                mediaChecksums[fallbackRel] = {
                  'sha256': hash,
                  'bytes': bytes.length,
                };
                totalUncompressedBytes += bytes.length;
              }
            } catch (e) {
              debugPrint(
                '[CardPackageService] Could not embed asset fallback for $trimmed: $e',
              );
            }
          }
          return trimmed;
        }

        if (copiedMediaBySource.containsKey(trimmed)) {
          return copiedMediaBySource[trimmed];
        }

        final sourceFile = File(trimmed);
        if (!await sourceFile.exists() || await sourceFile.length() <= 0) {
          return null;
        }

        final hash = await _sha256File(sourceFile);
        final length = await sourceFile.length();
        final ext = _extensionLower(
          trimmed,
          fallback: isVoice ? '.m4a' : '.webp',
        );
        final prefix = isVoice ? 'voice' : (ext == '.gif' ? 'anim' : 'img');
        final relPath = await uniqueStagedPath(
          basePrefix: prefix,
          hash: hash,
          ext: ext,
          subFolder: 'media',
        );
        final destFile = File('${stagingDir.path}/$relPath');
        if (!await destFile.exists()) {
          await sourceFile.copy(destFile.path);
          totalUncompressedBytes += length;
        }
        mediaChecksums[relPath] = {
          'sha256': hash,
          'bytes': length,
        };
        copiedMediaBySource[trimmed] = relPath;
        return relPath;
      }

      Future<AACCard> cloneForExport(AACCard card) async {
        if (cancellationToken?.isCancelled ?? false) {
          throw const CardPackageException('Export cancelled.');
        }
        final stagedImg = await stageMedia(card.imagePath, isVoice: false);
        final stagedVoice = await stageMedia(card.voicePath, isVoice: true);
        final children = <AACCard>[];
        for (final sub in card.subCards) {
          children.add(await cloneForExport(sub));
        }
        return AACCard(
          id: card.id,
          label: card.label,
          labelSinhala: card.labelSinhala,
          labelTamil: card.labelTamil,
          imagePath: stagedImg,
          voicePath: stagedVoice,
          category: card.category,
          colorValue: StarterPackService.resolveCardColorValue(card),
          type: card.type,
          subCards: children,
        );
      }

      final exportedCards = <AACCard>[];
      for (final item in itemsToExport) {
        exportedCards.add(await cloneForExport(item));
      }

      final cardsJsonStr =
          jsonEncode(exportedCards.map((c) => c.toJson()).toList());
      final cardsFile = File('${packageDir.path}/cards.json');
      await cardsFile.writeAsString(cardsJsonStr, flush: true);
      totalUncompressedBytes += utf8.encode(cardsJsonStr).length;

      final packageId =
          'pkg_${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';
      final folderCount = _countFolders(exportedCards);
      final manifest = <String, dynamic>{
        'packageType': packageType,
        'formatVersion': formatVersion,
        'minImportFormatVersion': 1,
        'packageId': packageId,
        'packageName': baseLabel,
        'appVersion': appVersion,
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
        'rootItemCount': exportedCards.length,
        'totalCardCount': totalCards,
        'totalFolderCount': folderCount,
        'mediaCount': copiedMediaBySource.length,
        'totalUncompressedBytes': totalUncompressedBytes,
        'mediaChecksums': mediaChecksums,
        'assetFallbacks': assetFallbacks,
        'assetHashes': assetHashes,
      };
      final manifestStr = const JsonEncoder.withIndent('  ').convert(manifest);
      await File('${stagingDir.path}/manifest.json')
          .writeAsString(manifestStr, flush: true);

      if (cancellationToken?.isCancelled ?? false) {
        throw const CardPackageException('Export cancelled.');
      }

      final tmpZip = File('${outFile.path}.tmp');
      final encoder = ZipFileEncoder();
      encoder.create(tmpZip.path);
      await encoder.addDirectory(stagingDir, includeDirName: false);
      encoder.close();

      if (await outFile.exists()) {
        await outFile.delete();
      }
      await tmpZip.rename(outFile.path);

      final sizeBytes = await outFile.length();
      return CardPackageExportResult(
        packageFile: outFile,
        packageId: packageId,
        rootItemCount: exportedCards.length,
        totalCardCount: totalCards,
        totalFolderCount: folderCount,
        mediaCount: copiedMediaBySource.length,
        sizeBytes: sizeBytes,
      );
    } finally {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
    }
  }

  /// Extracts, validates, verifies checksums, and computes destination-scoped
  /// duplicate counts into an isolated staging directory without mutating app state.
  static Future<CardPackagePreview> stageAndInspectPackage({
    required File sourceFile,
    required List<AACCard> currentCards,
    String? displayName,
    ImportDestinationMode destinationMode = ImportDestinationMode.homeRoot,
    String? targetFolderId,
    Future<ByteData?> Function(String assetPath)? assetLoader,
    CardPackageCancellationToken? cancellationToken,
  }) async {
    if (!await sourceFile.exists()) {
      throw const CardPackageException(
        'Selected package file does not exist.',
        code: CardPackageErrorCode.fileUnavailable,
      );
    }
    final compressedSize = await sourceFile.length();
    if (compressedSize <= 0) {
      throw const CardPackageException(
        'Selected package file is empty.',
        code: CardPackageErrorCode.emptyFile,
      );
    }
    if (compressedSize > maxCompressedBytes) {
      throw const CardPackageException(
        'Selected package exceeds the maximum 100 MB size limit.',
        code: CardPackageErrorCode.fileTooLarge,
      );
    }
    if (!await hasValidZipHeader(sourceFile)) {
      throw const CardPackageException(
        'Please select a valid Simple AAC shared card package (.simpleaac.zip or .sacc).',
        code: CardPackageErrorCode.unsupportedFormat,
      );
    }

    final stagingDir = await Directory.systemTemp.createTemp('aac_pkg_import_');
    try {
      await _safeExtractArchive(
        sourceFile,
        stagingDir,
        compressedSize,
        cancellationToken,
      );

      final manifestFile = File('${stagingDir.path}/manifest.json');
      if (!await manifestFile.exists()) {
        final hasBackupCards =
            await File('${stagingDir.path}/cards.json').exists() ||
                await File('${stagingDir.path}/AAC_Backup/cards.json').exists();
        if (hasBackupCards) {
          throw const CardPackageException(
            'This file is a full backup ZIP. Please use Import Restore instead.',
            code: CardPackageErrorCode.fullBackupWrongRoute,
          );
        }
        throw const CardPackageException(
          'Invalid card package: manifest.json is missing.',
          code: CardPackageErrorCode.unsupportedFormat,
        );
      }

      final dynamic manifestRaw;
      try {
        manifestRaw = jsonDecode(await manifestFile.readAsString());
      } catch (_) {
        throw const CardPackageException(
          'Invalid card package: unreadable manifest.json.',
        );
      }
      if (manifestRaw is! Map) {
        throw const CardPackageException('Invalid manifest format.');
      }
      if (manifestRaw['packageType'] != packageType) {
        throw const CardPackageException(
          'Selected file is not a valid Simple AAC card package.',
        );
      }
      final pkgFormatVersion = (manifestRaw['formatVersion'] as num?)?.toInt() ?? 0;
      final minImportVersion =
          (manifestRaw['minImportFormatVersion'] as num?)?.toInt() ??
              pkgFormatVersion;
      if (pkgFormatVersion <= 0 || minImportVersion > maxSupportedFormatVersion) {
        throw const CardPackageException(
          'This card package was created by a newer version of Simple AAC. Please update the app.',
        );
      }

      final cardsFile = File('${stagingDir.path}/package/cards.json');
      if (!await cardsFile.exists()) {
        throw const CardPackageException(
          'Invalid card package: package/cards.json is missing.',
        );
      }
      if (await cardsFile.length() > maxCardsJsonBytes) {
        throw const CardPackageException(
          'package/cards.json exceeds maximum safe metadata size.',
        );
      }

      final dynamic decodedCards = jsonDecode(await cardsFile.readAsString());
      if (decodedCards is! List) {
        throw const CardPackageException('Invalid package/cards.json structure.');
      }

      final parsedCards = <AACCard>[];
      for (final item in decodedCards) {
        if (item is Map) {
          parsedCards.add(AACCard.fromJson(Map<String, dynamic>.from(item)));
        }
      }
      if (parsedCards.isEmpty) {
        throw const CardPackageException('Card package contains no cards.');
      }

      final totalCards = CardStorageService.countCards(parsedCards);
      if (totalCards > maxCardCount) {
        throw const CardPackageException(
          'Package exceeds maximum allowed 2,000 cards.',
        );
      }
      if (_maxDepthOf(parsedCards) > maxFolderDepth) {
        throw const CardPackageException(
          'Package exceeds maximum allowed 10 folder levels.',
        );
      }

      final mediaChecksums = <String, String>{};
      final rawChecksums = manifestRaw['mediaChecksums'];
      if (rawChecksums is Map) {
        for (final entry in rawChecksums.entries) {
          final key = entry.key.toString();
          final val = entry.value;
          if (val is Map && val['sha256'] != null) {
            mediaChecksums[key] = val['sha256'].toString();
          }
        }
      }

      final assetFallbacks = <String, String>{};
      final rawFallbacks = manifestRaw['assetFallbacks'];
      if (rawFallbacks is Map) {
        for (final entry in rawFallbacks.entries) {
          assetFallbacks[entry.key.toString()] = entry.value.toString();
        }
      }

      final assetHashes = <String, String>{};
      final rawAssetHashes = manifestRaw['assetHashes'];
      if (rawAssetHashes is Map) {
        for (final entry in rawAssetHashes.entries) {
          assetHashes[entry.key.toString()] = entry.value.toString();
        }
      }

      await _validateCardsAndMedia(
        parsedCards,
        stagingDir: stagingDir,
        expectedChecksums: mediaChecksums,
        assetFallbacks: assetFallbacks,
      );

      final duplicateCount = await countDuplicatesForDestination(
        incomingCards: parsedCards,
        currentCards: currentCards,
        destinationMode: destinationMode,
        targetFolderId: targetFolderId,
        stagingDir: stagingDir,
        assetFallbacks: assetFallbacks,
        assetHashes: assetHashes,
        assetLoader: assetLoader,
      );

      final pkgId = manifestRaw['packageId']?.toString() ?? 'unknown';
      final mediaCount = (manifestRaw['mediaCount'] as num?)?.toInt() ?? 0;
      final estimatedBytes =
          (manifestRaw['totalUncompressedBytes'] as num?)?.toInt() ?? compressedSize;

      final resolvedName = resolveUserFacingPackageName(
        manifestPackageName: manifestRaw['packageName']?.toString(),
        parsedCards: parsedCards,
        rawFileName: displayName ?? _basename(sourceFile.path),
      );

      return CardPackagePreview(
        packageName: resolvedName,
        packageId: pkgId,
        formatVersion: pkgFormatVersion,
        rootItemCount: parsedCards.length,
        totalCardCount: totalCards,
        totalFolderCount: _countFolders(parsedCards),
        mediaCount: mediaCount,
        estimatedBytes: estimatedBytes,
        duplicateCount: duplicateCount,
        newCardCount: parsedCards.length - duplicateCount,
        rootCards: parsedCards,
        stagingDirPath: stagingDir.path,
        assetFallbacks: assetFallbacks,
        assetHashes: assetHashes,
        mediaChecksums: mediaChecksums,
      );
    } catch (e) {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
      if (e is CardPackageException) rethrow;
      throw CardPackageException('Failed to inspect card package: $e');
    }
  }

  /// Recalculates duplicate counts when the user changes import destination in UI.
  static Future<int> countDuplicatesForDestination({
    required List<AACCard> incomingCards,
    required List<AACCard> currentCards,
    required ImportDestinationMode destinationMode,
    String? targetFolderId,
    required Directory stagingDir,
    required Map<String, String> assetFallbacks,
    required Map<String, String> assetHashes,
    Future<ByteData?> Function(String assetPath)? assetLoader,
  }) async {
    if (destinationMode == ImportDestinationMode.separateFolder) {
      // A brand-new wrapper folder cannot collide with existing root items' contents
      return 0;
    }
    final destScopeCards = _resolveDestinationScope(
      currentCards,
      destinationMode: destinationMode,
      targetFolderId: targetFolderId,
    );
    final existingFingerprints = <String>{};
    for (final card in destScopeCards) {
      existingFingerprints.add(
        await computeCardFingerprint(
          card,
          assetLoader: assetLoader,
        ),
      );
    }

    var duplicateCount = 0;
    for (final incoming in incomingCards) {
      final fp = await computeCardFingerprint(
        incoming,
        stagingDir: stagingDir,
        assetFallbacks: assetFallbacks,
        assetHashes: assetHashes,
        assetLoader: assetLoader,
      );
      if (existingFingerprints.contains(fp)) {
        duplicateCount++;
      }
    }
    return duplicateCount;
  }

  /// Commits a staged import atomically across media files, `aac_cards_v1.json`,
  /// and `visibleCardIdsByParent` in SharedPreferences, rolling back on failure.
  static Future<CardPackageImportResult> commitStagedImport({
    required CardPackagePreview preview,
    required List<AACCard> activeCards,
    required Map<String, Set<String>> visibleCardIdsByParent,
    ImportDestinationMode destinationMode = ImportDestinationMode.homeRoot,
    String? targetFolderId,
    String? separateFolderName,
    DuplicatePolicy duplicatePolicy = DuplicatePolicy.skipDuplicates,
    Future<ByteData?> Function(String assetPath)? assetLoader,
    CardPackageCancellationToken? cancellationToken,
  }) async {
    if (_isCommitInProgress) {
      throw const CardPackageException(
        'Another import operation is already in progress.',
      );
    }
    _isCommitInProgress = true;

    final stagingDir = Directory(preview.stagingDirPath);
    final docsDir = await _resolveDocsDir();
    final journalFile = File('${docsDir.path}/$_journalFileName');

    // Snapshots for rollback across metadata, media, and preferences
    final previousCardsJson =
        activeCards.map((c) => AACCard.fromJson(c.toJson())).toList();
    final previousVisibleJson = visibleCardIdsByParent.map(
      (k, v) => MapEntry(k, Set<String>.from(v)),
    );
    final List<File> newlyCreatedMediaFiles = [];

    try {
      if (cancellationToken?.isCancelled ?? false) {
        throw const CardPackageException('Import cancelled before commit.');
      }
      if (!await stagingDir.exists()) {
        throw const CardPackageException(
          'Import staging directory no longer exists.',
        );
      }

      // Concurrent modification check: revalidate destination folder
      AACCard? existingTargetFolder;
      if (destinationMode == ImportDestinationMode.existingFolder) {
        if (targetFolderId == null || targetFolderId.isEmpty) {
          throw const CardPackageException('No destination folder selected.');
        }
        existingTargetFolder = _findCardById(targetFolderId, activeCards);
        if (existingTargetFolder == null || !existingTargetFolder.isFolder) {
          throw const CardPackageException(
            'Selected destination folder no longer exists.',
          );
        }
      }

      // Collect IDs from both active cards and Recycle Bin so IDs never collide
      final existingIds = _collectAllIds(activeCards);
      try {
        final binEntries = await RecycleBinService.instance.loadEntries();
        for (final entry in binEntries) {
          existingIds.addAll(_collectAllIds([entry.card]));
        }
      } catch (_) {}

      // Revalidate duplicate decisions against the LATEST activeCards
      final destScopeCards = _resolveDestinationScope(
        activeCards,
        destinationMode: destinationMode,
        targetFolderId: targetFolderId,
      );
      final existingFingerprints = <String>{};
      for (final c in destScopeCards) {
        existingFingerprints.add(
          await computeCardFingerprint(c, assetLoader: assetLoader),
        );
      }

      final cardsToInsert = <AACCard>[];
      var skippedDuplicates = 0;
      var copiedMediaCount = 0;

      for (final incoming in preview.rootCards) {
        if (duplicatePolicy == DuplicatePolicy.skipDuplicates &&
            destinationMode != ImportDestinationMode.separateFolder) {
          final fp = await computeCardFingerprint(
            incoming,
            stagingDir: stagingDir,
            assetFallbacks: preview.assetFallbacks,
            assetHashes: preview.assetHashes,
            assetLoader: assetLoader,
          );
          if (existingFingerprints.contains(fp)) {
            skippedDuplicates++;
            continue;
          }
        }

        final remapped = await _remapAndStageCardTree(
          incoming,
          stagingDir: stagingDir,
          existingIds: existingIds,
          assetFallbacks: preview.assetFallbacks,
          assetHashes: preview.assetHashes,
          assetLoader: assetLoader,
          createdMediaTracker: newlyCreatedMediaFiles,
          onMediaCopied: () => copiedMediaCount++,
        );
        cardsToInsert.add(remapped);
      }

      if (cancellationToken?.isCancelled ?? false) {
        throw const CardPackageException('Import cancelled before commit.');
      }

      if (cardsToInsert.isEmpty) {
        return CardPackageImportResult(
          importedRootCount: 0,
          importedTotalCardCount: 0,
          importedFolderCount: 0,
          skippedDuplicateCount: skippedDuplicates,
          copiedMediaCount: 0,
          newlyAddedRootIds: const [],
        );
      }

      // Track pending visibility additions for journal recovery
      final Map<String, List<String>> pendingVisibleAdditions = {};
      final addedRootIds = <String>[];
      String? createdWrapperFolderId;

      if (destinationMode == ImportDestinationMode.managedImports) {
        final existingManaged = _findCardById(managedImportsFolderId, activeCards);
        if (existingManaged != null && existingManaged.isFolder) {
          existingManaged.subCards.addAll(cardsToInsert);
          _addVisibilityEntries(
            visibleCardIdsByParent,
            existingManaged.id,
            cardsToInsert.map((c) => c.id),
            pendingVisibleAdditions,
          );
          addedRootIds.addAll(cardsToInsert.map((c) => c.id));
        } else {
          final managedFolder = AACCard(
            id: managedImportsFolderId,
            label: 'Imports',
            labelSinhala: 'ආයාත',
            labelTamil: 'இறக்குமதிகள்',
            colorValue: cardsToInsert.first.colorValue,
            category: cardsToInsert.first.category,
            type: 'folder',
            subCards: cardsToInsert,
          );
          activeCards.add(managedFolder);
          _addVisibilityEntries(
            visibleCardIdsByParent,
            '__root__',
            [managedImportsFolderId],
            pendingVisibleAdditions,
          );
          _addVisibilityEntries(
            visibleCardIdsByParent,
            managedImportsFolderId,
            cardsToInsert.map((c) => c.id),
            pendingVisibleAdditions,
          );
          addedRootIds.add(managedImportsFolderId);
          createdWrapperFolderId = managedImportsFolderId;
        }
      } else if (destinationMode == ImportDestinationMode.separateFolder) {
        final wrapperId = _nextSafeLocalId(existingIds);
        final wrapperLabel = (separateFolderName != null &&
                separateFolderName.trim().isNotEmpty)
            ? separateFolderName.trim()
            : preview.packageName.replaceAll(fileExtension, '');
        final wrapper = AACCard(
          id: wrapperId,
          label: wrapperLabel,
          colorValue: cardsToInsert.first.colorValue,
          imagePath: cardsToInsert.first.imagePath,
          category: cardsToInsert.first.category,
          type: 'folder',
          subCards: cardsToInsert,
        );
        activeCards.add(wrapper);
        _addVisibilityEntries(
          visibleCardIdsByParent,
          '__root__',
          [wrapperId],
          pendingVisibleAdditions,
        );
        _addVisibilityEntries(
          visibleCardIdsByParent,
          wrapperId,
          cardsToInsert.map((c) => c.id),
          pendingVisibleAdditions,
        );
        addedRootIds.add(wrapperId);
        createdWrapperFolderId = wrapperId;
      } else if (destinationMode == ImportDestinationMode.existingFolder &&
          existingTargetFolder != null) {
        existingTargetFolder.subCards.addAll(cardsToInsert);
        _addVisibilityEntries(
          visibleCardIdsByParent,
          existingTargetFolder.id,
          cardsToInsert.map((c) => c.id),
          pendingVisibleAdditions,
        );
        addedRootIds.addAll(cardsToInsert.map((c) => c.id));
      } else {
        activeCards.addAll(cardsToInsert);
        _addVisibilityEntries(
          visibleCardIdsByParent,
          '__root__',
          cardsToInsert.map((c) => c.id),
          pendingVisibleAdditions,
        );
        addedRootIds.addAll(cardsToInsert.map((c) => c.id));
      }

      for (final inserted in cardsToInsert) {
        _registerNestedFolderVisibility(inserted, visibleCardIdsByParent);
      }

      if (CardStorageService.hasDuplicateOrEmptyIds(activeCards)) {
        CardStorageService.repairDuplicateCardIdsInMemory(activeCards);
      }

      // Write crash-recovery journal before atomic commit
      await journalFile.writeAsString(
        jsonEncode({
          'pendingMediaPaths':
              newlyCreatedMediaFiles.map((f) => f.path).toList(),
          'pendingVisibleAdditions': pendingVisibleAdditions,
        }),
        flush: true,
      );

      if (simulateProcessDeathAfterMediaCopy) {
        throw const CardPackageException(
          'Simulated process death after media copy.',
        );
      }
      if (simulateFailureBeforeCommit) {
        throw const CardPackageException('Simulated commit failure for test.');
      }

      // Persist both cards and visibility preferences
      await CardStorageService.saveCards(activeCards);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'visibleCardIdsByParent',
        jsonEncode(
          visibleCardIdsByParent.map((k, v) => MapEntry(k, v.toList())),
        ),
      );

      if (await journalFile.exists()) {
        await journalFile.delete();
      }

      return CardPackageImportResult(
        importedRootCount: cardsToInsert.length,
        importedTotalCardCount: CardStorageService.countCards(cardsToInsert),
        importedFolderCount: _countFolders(cardsToInsert) +
            (createdWrapperFolderId != null ? 1 : 0),
        skippedDuplicateCount: skippedDuplicates,
        copiedMediaCount: copiedMediaCount,
        newlyAddedRootIds: addedRootIds,
        createdWrapperFolderId: createdWrapperFolderId,
      );
    } catch (e) {
      // Full rollback: cards, visibility map, and newly copied media files
      activeCards
        ..clear()
        ..addAll(previousCardsJson);
      visibleCardIdsByParent
        ..clear()
        ..addAll(previousVisibleJson);
      for (final created in newlyCreatedMediaFiles) {
        try {
          if (await created.exists()) {
            await created.delete();
          }
        } catch (_) {}
      }
      if (await journalFile.exists()) {
        try {
          await journalFile.delete();
        } catch (_) {}
      }
      if (e is CardPackageException) rethrow;
      throw CardPackageException('Import commit failed and was rolled back: $e');
    } finally {
      _isCommitInProgress = false;
      await preview.disposeStaging();
    }
  }

  /// Returns true only when [file] starts with a standard ZIP signature
  /// (`PK\x03\x04`, `PK\x05\x06`, or `PK\x07\x08`) without reading the whole file.
  static Future<bool> hasValidZipHeader(File file) async {
    try {
      final raf = await file.open();
      try {
        final header = await raf.read(4);
        return hasValidZipMagicBytes(header);
      } finally {
        await raf.close();
      }
    } catch (_) {
      return false;
    }
  }

  static bool hasValidZipMagicBytes(List<int> header) {
    if (header.length < 4) return false;
    return header[0] == 0x50 &&
        header[1] == 0x4B &&
        ((header[2] == 0x03 && header[3] == 0x04) ||
            (header[2] == 0x05 && header[3] == 0x06) ||
            (header[2] == 0x07 && header[3] == 0x08));
  }

  static Future<void> _safeExtractArchive(
    File sourceFile,
    Directory stagingDir,
    int compressedArchiveBytes,
    CardPackageCancellationToken? cancellationToken,
  ) async {
    if (cancellationToken?.isCancelled ?? false) {
      throw const CardPackageException(
        'Import cancelled.',
        code: CardPackageErrorCode.cancelled,
      );
    }
    final sourcePath = sourceFile.path;
    final stagingPath = stagingDir.path;
    await Isolate.run(() => _extractArchiveInIsolate(
          sourcePath: sourcePath,
          stagingPath: stagingPath,
          compressedArchiveBytes: compressedArchiveBytes,
        ));
    if (cancellationToken?.isCancelled ?? false) {
      throw const CardPackageException(
        'Import cancelled.',
        code: CardPackageErrorCode.cancelled,
      );
    }
  }

  static void _extractArchiveInIsolate({
    required String sourcePath,
    required String stagingPath,
    required int compressedArchiveBytes,
  }) {
    final stagingRoot = Directory(stagingPath).absolute.path.replaceAll('\\', '/');
    final input = InputFileStream(sourcePath);
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeBuffer(input);
      } catch (_) {
        throw const CardPackageException(
          'The selected archive is corrupted or incomplete.',
          code: CardPackageErrorCode.corruptedArchive,
        );
      }
      if (archive.isEmpty) {
        throw const CardPackageException(
          'The selected archive is empty or corrupted.',
          code: CardPackageErrorCode.corruptedArchive,
        );
      }
      if (archive.length > maxEntryCount) {
        throw const CardPackageException(
          'Archive exceeds maximum safe entry count.',
          code: CardPackageErrorCode.invalidPackage,
        );
      }
      final seenEntries = <String>{};
      var totalDeclaredBytes = 0;
      var totalUncompressed = 0;

      for (final entry in archive) {
        if (entry.isSymbolicLink) {
          throw const CardPackageException(
            'Archive contains unsupported symbolic links.',
            code: CardPackageErrorCode.invalidPackage,
          );
        }
        final rawName = entry.name.replaceAll('\\', '/');
        if (rawName.isEmpty ||
            rawName.startsWith('/') ||
            rawName.contains(':') ||
            rawName.split('/').any((seg) => seg == '..')) {
          throw const CardPackageException(
            'Archive contains unsafe path traversal entries.',
            code: CardPackageErrorCode.invalidPackage,
          );
        }
        if (!seenEntries.add(rawName)) {
          throw const CardPackageException(
            'Archive contains duplicate entry names.',
            code: CardPackageErrorCode.invalidPackage,
          );
        }

        final outPath = '$stagingPath/$rawName';
        final resolvedOut = File(outPath).absolute.path.replaceAll('\\', '/');
        if (resolvedOut != stagingRoot &&
            !resolvedOut.startsWith('$stagingRoot/')) {
          throw const CardPackageException(
            'Archive entry escapes staging directory.',
            code: CardPackageErrorCode.invalidPackage,
          );
        }

        if (entry.isFile) {
          final isExpectedPath = rawName == 'manifest.json' ||
              rawName == 'package/cards.json' ||
              rawName == 'cards.json' ||
              rawName == 'AAC_Backup/cards.json' ||
              rawName.startsWith('package/media/') ||
              rawName.startsWith('package/assets_fallback/');
          if (!isExpectedPath) {
            throw CardPackageException(
              'Archive contains unexpected file: $rawName',
              code: CardPackageErrorCode.unsupportedFormat,
            );
          }

          // Pre-allocation bounds check from ZIP header
          final declaredSize = entry.size;
          if (declaredSize < 0 ||
              declaredSize > maxSingleEntryBytes ||
              totalDeclaredBytes + declaredSize > maxUncompressedBytes) {
            throw const CardPackageException(
              'Archive entry exceeds safe size limits.',
              code: CardPackageErrorCode.fileTooLarge,
            );
          }
          totalDeclaredBytes += declaredSize;
          if (compressedArchiveBytes > 0 &&
              (totalDeclaredBytes / compressedArchiveBytes) > maxCompressionRatio) {
            throw const CardPackageException(
              'Archive compression ratio exceeds safe threshold.',
              code: CardPackageErrorCode.invalidPackage,
            );
          }

          final outFile = File(outPath);
          outFile.parent.createSync(recursive: true);
          final outStream = OutputFileStream(outFile.path);
          try {
            entry.writeContent(outStream, freeMemory: true);
          } finally {
            outStream.closeSync();
            entry.clear();
          }

          final actualLen = outFile.lengthSync();
          if (actualLen > maxSingleEntryBytes) {
            outFile.deleteSync();
            throw const CardPackageException(
              'Archive entry exceeds 50 MB single-file limit.',
              code: CardPackageErrorCode.fileTooLarge,
            );
          }
          totalUncompressed += actualLen;
          if (totalUncompressed > maxUncompressedBytes) {
            outFile.deleteSync();
            throw const CardPackageException(
              'Archive exceeds 250 MB total uncompressed limit.',
              code: CardPackageErrorCode.fileTooLarge,
            );
          }
          if (compressedArchiveBytes > 0 &&
              (totalUncompressed / compressedArchiveBytes) > maxCompressionRatio) {
            outFile.deleteSync();
            throw const CardPackageException(
              'Archive compression ratio exceeds safe threshold.',
              code: CardPackageErrorCode.invalidPackage,
            );
          }
        } else {
          Directory(outPath).createSync(recursive: true);
        }
      }
    } finally {
      input.closeSync();
    }
  }

  static Future<void> _validateImageFileHeader(File file) async {
    final fileLen = await file.length();
    if (fileLen <= 0) {
      throw const CardPackageException('Media file is empty.');
    }
    const int headerLimit = 64 * 1024;
    final headerBuilder = BytesBuilder(copy: false);
    await for (final chunk in file.openRead(0, fileLen < headerLimit ? fileLen : headerLimit)) {
      headerBuilder.add(chunk);
    }
    final headerBytes = headerBuilder.takeBytes();
    if (headerBytes.length >= 12) {
      try {
        final decoder = img_pkg.findDecoderForData(headerBytes);
        if (decoder != null) {
          final info = decoder.startDecode(headerBytes);
          if (info != null) {
            if (info.width > maxImageDimension || info.height > maxImageDimension) {
              throw const CardPackageException(
                'Image dimensions exceed maximum supported 8192x8192 limit.',
              );
            }
            return;
          }
          // Fallback only for relatively small images whose metadata appears after 64 KB
          if (fileLen > headerLimit && fileLen <= 4 * 1024 * 1024) {
            final fullBytes = await file.readAsBytes();
            final fullInfo = decoder.startDecode(fullBytes);
            if (fullInfo != null &&
                (fullInfo.width > maxImageDimension ||
                    fullInfo.height > maxImageDimension)) {
              throw const CardPackageException(
                'Image dimensions exceed maximum supported 8192x8192 limit.',
              );
            }
          }
        }
      } catch (e) {
        if (e is CardPackageException) rethrow;
      }
    }
  }

  static Future<void> _validateCardsAndMedia(
    List<AACCard> cards, {
    required Directory stagingDir,
    required Map<String, String> expectedChecksums,
    required Map<String, String> assetFallbacks,
  }) async {
    final verifiedPaths = <String>{};

    Future<void> verifyStagedFile(
      String relPath, {
      required bool isVoice,
    }) async {
      final normalized = relPath.replaceAll('\\', '/');
      if (normalized.startsWith('/') ||
          normalized.split('/').any((seg) => seg == '..')) {
        throw const CardPackageException('Invalid media path in package.');
      }
      final ext = _extensionLower(normalized);
      final allowed = isVoice ? _allowedVoiceExtensions : _allowedImageExtensions;
      if (!allowed.contains(ext)) {
        throw CardPackageException('Unsupported media file type: $ext');
      }
      if (verifiedPaths.contains(normalized)) return;

      final file = File('${stagingDir.path}/$normalized');
      if (!await file.exists() || await file.length() <= 0) {
        throw CardPackageException('Missing or empty media file: $normalized');
      }
      final expectedHash = expectedChecksums[normalized];
      if (expectedHash != null && expectedHash.isNotEmpty) {
        final actualHash = await _sha256File(file);
        if (actualHash != expectedHash) {
          throw CardPackageException(
            'Media integrity check failed for $normalized.',
          );
        }
      }
      if (!isVoice) {
        await _validateImageFileHeader(file);
      }
      verifiedPaths.add(normalized);
    }

    Future<void> walk(AACCard card) async {
      final img = card.imagePath?.trim();
      if (img != null && img.isNotEmpty) {
        if (img.startsWith('http://') || img.startsWith('https://')) {
          throw const CardPackageException(
            'External URLs are not permitted in portable card packages.',
          );
        }
        if (img.startsWith('assets/')) {
          final fallback = assetFallbacks[img];
          if (fallback != null && fallback.isNotEmpty) {
            await verifyStagedFile(fallback, isVoice: false);
          }
        } else {
          await verifyStagedFile(img, isVoice: false);
        }
      }

      final voice = card.voicePath?.trim();
      if (voice != null && voice.isNotEmpty) {
        if (voice.startsWith('http://') || voice.startsWith('https://')) {
          throw const CardPackageException(
            'External URLs are not permitted in portable card packages.',
          );
        }
        await verifyStagedFile(voice, isVoice: true);
      }

      for (final sub in card.subCards) {
        await walk(sub);
      }
    }

    for (final c in cards) {
      await walk(c);
    }
  }

  static Future<String> computeCardFingerprint(
    AACCard card, {
    Directory? stagingDir,
    Map<String, String>? assetFallbacks,
    Map<String, String>? assetHashes,
    Future<ByteData?> Function(String assetPath)? assetLoader,
  }) async {
    Future<String> mediaSig(String? path) async {
      if (path == null || path.trim().isEmpty) return '';
      final p = path.trim();
      if (p.startsWith('assets/')) {
        // Prefer actual asset content hash when available
        final declaredHash = assetHashes?[p];
        if (declaredHash != null && declaredHash.isNotEmpty) {
          return 'sha256:$declaredHash';
        }
        final fallbackRel = assetFallbacks?[p];
        if (fallbackRel != null && stagingDir != null) {
          final fbFile = File('${stagingDir.path}/$fallbackRel');
          if (await fbFile.exists()) {
            return 'sha256:${await _sha256File(fbFile)}';
          }
        }
        final loader = assetLoader ?? _defaultAssetLoader;
        final bd = await loader(p);
        if (bd != null) {
          final bytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
          return 'sha256:${_sha256Bytes(bytes)}';
        }
        return 'asset:$p';
      }
      final file = stagingDir != null && !p.startsWith('/')
          ? File('${stagingDir.path}/$p')
          : File(p);
      if (await file.exists()) {
        return 'sha256:${await _sha256File(file)}';
      }
      return 'missing:$p';
    }

    final imgSig = await mediaSig(card.imagePath);
    final voiceSig = await mediaSig(card.voicePath);
    final childSigs = <String>[];
    for (final sub in card.subCards) {
      childSigs.add(
        await computeCardFingerprint(
          sub,
          stagingDir: stagingDir,
          assetFallbacks: assetFallbacks,
          assetHashes: assetHashes,
          assetLoader: assetLoader,
        ),
      );
    }

    final canonical = jsonEncode([
      card.type,
      card.label.trim(),
      card.labelSinhala?.trim() ?? '',
      card.labelTamil?.trim() ?? '',
      card.category.trim(),
      card.colorValue,
      imgSig,
      voiceSig,
      childSigs,
    ]);
    return _sha256Bytes(utf8.encode(canonical));
  }

  static Future<AACCard> _remapAndStageCardTree(
    AACCard source, {
    required Directory stagingDir,
    required Set<String> existingIds,
    required Map<String, String> assetFallbacks,
    required Map<String, String> assetHashes,
    Future<ByteData?> Function(String assetPath)? assetLoader,
    required List<File> createdMediaTracker,
    required VoidCallback onMediaCopied,
  }) async {
    final newId = _nextSafeLocalId(existingIds);

    Future<String?> resolveMedia(String? sourcePath, {required bool isVoice}) async {
      if (sourcePath == null || sourcePath.trim().isEmpty) return null;
      final trimmed = sourcePath.trim();

      if (trimmed.startsWith('assets/')) {
        final loader = assetLoader ?? _defaultAssetLoader;
        final localAsset = await loader(trimmed);
        final expectedHash = assetHashes[trimmed];

        var assetMatches = localAsset != null;
        if (assetMatches && expectedHash != null && expectedHash.isNotEmpty) {
          final localBytes = localAsset.buffer.asUint8List(
            localAsset.offsetInBytes,
            localAsset.lengthInBytes,
          );
          assetMatches = _sha256Bytes(localBytes) == expectedHash;
        }
        if (assetMatches) {
          return trimmed;
        }

        // Absent or differing bytes: use verified embedded fallback
        final fallbackRel = assetFallbacks[trimmed];
        if (fallbackRel == null || fallbackRel.isEmpty) {
          return null;
        }
        final fallbackFile = File('${stagingDir.path}/$fallbackRel');
        if (!await fallbackFile.exists()) return null;
        return await _installMediaFileSha256Safe(
          fallbackFile,
          cardId: newId,
          mediaType: 'images',
          createdMediaTracker: createdMediaTracker,
          onCopied: onMediaCopied,
        );
      }

      final stagedFile = File('${stagingDir.path}/$trimmed');
      if (!await stagedFile.exists()) return null;
      return await _installMediaFileSha256Safe(
        stagedFile,
        cardId: newId,
        mediaType: isVoice ? 'voices' : 'images',
        createdMediaTracker: createdMediaTracker,
        onCopied: onMediaCopied,
      );
    }

    final newImage = await resolveMedia(source.imagePath, isVoice: false);
    final newVoice = await resolveMedia(source.voicePath, isVoice: true);

    final remappedChildren = <AACCard>[];
    for (final child in source.subCards) {
      remappedChildren.add(
        await _remapAndStageCardTree(
          child,
          stagingDir: stagingDir,
          existingIds: existingIds,
          assetFallbacks: assetFallbacks,
          assetHashes: assetHashes,
          assetLoader: assetLoader,
          createdMediaTracker: createdMediaTracker,
          onMediaCopied: onMediaCopied,
        ),
      );
    }

    return AACCard(
      id: newId,
      label: source.label,
      labelSinhala: source.labelSinhala,
      labelTamil: source.labelTamil,
      imagePath: newImage,
      voicePath: newVoice,
      category: source.category,
      colorValue: source.colorValue,
      type: source.type,
      subCards: remappedChildren,
    );
  }

  static Future<String> _installMediaFileSha256Safe(
    File stagedFile, {
    required String cardId,
    required String mediaType,
    required List<File> createdMediaTracker,
    required VoidCallback onCopied,
  }) async {
    final mediaDir = await CardStorageService.mediaDirectory(mediaType);
    final sourceHash = await _sha256File(stagedFile);
    final sourceLen = await stagedFile.length();
    final ext = _extensionLower(
      stagedFile.path,
      fallback: mediaType == 'voices' ? '.m4a' : '.webp',
    );

    // Deduplicate against existing files in mediaDir by SHA-256 content
    await for (final entity in mediaDir.list()) {
      if (entity is File && await entity.length() == sourceLen) {
        if (await _sha256File(entity) == sourceHash) {
          return entity.path;
        }
      }
    }

    final timestamp = DateTime.now().microsecondsSinceEpoch;
    var targetFile = File(
      '${mediaDir.path}/${mediaType}_${cardId}_${timestamp}_${_idCounter++}$ext',
    );
    while (await targetFile.exists()) {
      targetFile = File(
        '${mediaDir.path}/${mediaType}_${cardId}_${timestamp}_${_idCounter++}$ext',
      );
    }

    await stagedFile.copy(targetFile.path);
    createdMediaTracker.add(targetFile);
    onCopied();
    return targetFile.path;
  }

  static String _nextSafeLocalId(Set<String> existingIds) {
    var candidate =
        'card_${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';
    while (existingIds.contains(candidate) ||
        candidate.startsWith('seed_') ||
        candidate.startsWith('simpleaac.starter.')) {
      candidate =
          'card_${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';
    }
    existingIds.add(candidate);
    return candidate;
  }

  static Set<String> _collectAllIds(List<AACCard> cards) {
    final ids = <String>{};
    void visit(AACCard c) {
      ids.add(c.id);
      for (final sub in c.subCards) {
        visit(sub);
      }
    }

    for (final card in cards) {
      visit(card);
    }
    return ids;
  }

  static AACCard? _findCardById(String id, List<AACCard> cards) {
    for (final c in cards) {
      if (c.id == id) return c;
      final found = _findCardById(id, c.subCards);
      if (found != null) return found;
    }
    return null;
  }

  static String resolveUserFacingPackageName({
    String? manifestPackageName,
    required List<AACCard> parsedCards,
    required String rawFileName,
  }) {
    final fromManifest = manifestPackageName?.trim();
    if (fromManifest != null &&
        fromManifest.isNotEmpty &&
        !_isInternalStagingName(fromManifest)) {
      return fromManifest;
    }
    if (parsedCards.length == 1 && parsedCards.first.label.trim().isNotEmpty) {
      return parsedCards.first.label.trim();
    }
    return sanitizeUserFacingPackageName(rawFileName);
  }

  static bool _isInternalStagingName(String raw) {
    final base = raw
        .replaceAll('\\', '/')
        .split('/')
        .last
        .replaceAll(RegExp(r'\.(sacc|simpleaac\.zip|zip)$', caseSensitive: false), '')
        .trim()
        .toLowerCase();
    return RegExp(r'^nearby[_ ]pkg[_ ]\d+$').hasMatch(base) ||
        RegExp(r'^import[_ ][0-9a-f-]{8,}$').hasMatch(base) ||
        RegExp(r'^picked[_ ]pkg[_ ]\d+$').hasMatch(base) ||
        RegExp(r'^doc-\d{8}-wa\d+$').hasMatch(base) ||
        base == 'shared_package';
  }

  static String sanitizeUserFacingPackageName(String raw) {
    if (_isInternalStagingName(raw)) {
      return 'Imported Cards';
    }
    final cleaned = raw
        .replaceAll('\\', '/')
        .split('/')
        .last
        .replaceAll(RegExp(r'\.(sacc|simpleaac\.zip|zip)$', caseSensitive: false), '')
        .replaceAll('_', ' ')
        .trim();
    return cleaned.isEmpty ? 'Imported Cards' : cleaned;
  }

  static List<AACCard> _resolveDestinationScope(
    List<AACCard> currentCards, {
    required ImportDestinationMode destinationMode,
    String? targetFolderId,
  }) {
    if (destinationMode == ImportDestinationMode.managedImports) {
      final managed = _findCardById(managedImportsFolderId, currentCards);
      if (managed != null && managed.isFolder) {
        return managed.subCards;
      }
      return const [];
    }
    if (destinationMode == ImportDestinationMode.existingFolder &&
        targetFolderId != null) {
      final folder = _findCardById(targetFolderId, currentCards);
      if (folder != null) return folder.subCards;
    }
    return currentCards;
  }

  static void _addVisibilityEntries(
    Map<String, Set<String>> visibleMap,
    String parentKey,
    Iterable<String> newIds,
    Map<String, List<String>> journalAdditions,
  ) {
    final existing = visibleMap[parentKey];
    if (existing != null) {
      existing.addAll(newIds);
      journalAdditions.putIfAbsent(parentKey, () => []).addAll(newIds);
    }
  }

  static void _registerNestedFolderVisibility(
    AACCard card,
    Map<String, Set<String>> visibleMap,
  ) {
    if (card.isFolder && card.subCards.isNotEmpty) {
      visibleMap[card.id] = card.subCards.map((c) => c.id).toSet();
      for (final sub in card.subCards) {
        _registerNestedFolderVisibility(sub, visibleMap);
      }
    }
  }
}
