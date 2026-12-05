import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/aac_card_model.dart';
import 'card_storage_service.dart';
import 'starter_pack_service.dart';

class BackupPayload {
  final List<AACCard> cards;
  final Map<String, dynamic> settings;
  final String? errorMessage;

  const BackupPayload({
    required this.cards,
    required this.settings,
    this.errorMessage,
  });
}

class BackupPreviewInfo {
  final int topLevelCardCount;
  final int totalCardCount;
  final int folderCount;
  final bool hasSettings;
  final int mediaFileCount;
  final bool isCardPackage;
  final String? errorMessage;

  const BackupPreviewInfo({
    required this.topLevelCardCount,
    required this.totalCardCount,
    required this.folderCount,
    required this.hasSettings,
    required this.mediaFileCount,
    this.isCardPackage = false,
    this.errorMessage,
  });

  bool get isValid => errorMessage == null && !isCardPackage && totalCardCount > 0;
}

class BackupService {
  static const MethodChannel _channel = MethodChannel('aac_backup');
  static const String fileExtension = '.zip';
  static const int maxBackupCompressedBytes = 250 * 1024 * 1024; // 250 MB

  static String formatManualBackupFilename([DateTime? when]) {
    final dt = when ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'SimpleAAC_Backup_${dt.year}-${two(dt.month)}-${two(dt.day)}_${two(dt.hour)}${two(dt.minute)}${two(dt.second)}$fileExtension';
  }
  static const int maxBackupUncompressedBytes = 512 * 1024 * 1024; // 512 MB
  static const int maxSingleEntryBytes = 50 * 1024 * 1024; // 50 MB
  static const int maxCardsJsonBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxSettingsJsonBytes = 1024 * 1024; // 1 MB
  static const int maxEntryCount = 5000;
  static const double maxCompressionRatio = 100.0;

  static String _basename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final parts = normalized.split('/');
    return parts.isEmpty ? path : parts.last;
  }

  static Future<void> _writeBackupToDirectory(
    List<AACCard> cards,
    Directory backupDir,
    Map<String, dynamic>? settings,
  ) async {
    final filesDir = Directory('${backupDir.path}/files');
    debugPrint(
      '[BackupService] writing backup to ${backupDir.path}: '
      '${cards.length} top-level cards, '
      '${CardStorageService.countCards(cards)} total cards',
    );

    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }

    final Map<String, String> pathMap = {};
    final Map<String, int> nameCounts = {};

    Future<String?> copyMedia(String? path) async {
      if (path == null) return null;
      if (_isAssetPath(path)) return path;
      final file = File(path);
      if (!await file.exists() || await file.length() <= 0) return null;
      if (pathMap.containsKey(path)) return pathMap[path];

      final base = _basename(path);
      final dot = base.lastIndexOf('.');
      final name = dot == -1 ? base : base.substring(0, dot);
      final ext = dot == -1 ? '' : base.substring(dot);
      final count = (nameCounts[base] ?? 0) + 1;
      nameCounts[base] = count;
      final fileName = count == 1 ? base : '${name}_$count$ext';
      final destPath = '${filesDir.path}/$fileName';

      await file.copy(destPath);
      final relPath = 'files/$fileName';
      pathMap[path] = relPath;
      debugPrint(
        '[BackupService] copied media into backup: source=$path, '
        'backupPath=$relPath',
      );
      return relPath;
    }

    Future<AACCard> cloneCard(AACCard card) async {
      final imagePath = await copyMedia(card.imagePath);
      final voicePath = await copyMedia(card.voicePath);
      final cloned = AACCard(
        id: card.id,
        label: card.label,
        labelSinhala: card.labelSinhala,
        labelTamil: card.labelTamil,
        imagePath: imagePath,
        voicePath: voicePath,
        category: card.category,
        colorValue: card.colorValue,
        type: card.type,
        subCards: [],
      );
      for (final sub in card.subCards) {
        cloned.subCards.add(await cloneCard(sub));
      }
      return cloned;
    }

    final List<AACCard> clonedCards = [];
    for (final card in cards) {
      clonedCards.add(await cloneCard(card));
    }

    final manifestFile = File('${backupDir.path}/cards.json');
    await manifestFile.writeAsString(
      jsonEncode(clonedCards.map((c) => c.toJson()).toList()),
    );

    if (settings != null && settings.isNotEmpty) {
      final settingsFile = File('${backupDir.path}/settings.json');
      await settingsFile.writeAsString(jsonEncode(settings));
    }
  }

  static Future<File?> buildBackupZipFile(
    List<AACCard> cards, {
    required File outputFile,
    Map<String, dynamic>? settings,
  }) async {
    final tempDir = await Directory.systemTemp.createTemp('aac_backup_');
    final backupRoot = Directory('${tempDir.path}/AAC_Backup');
    final tmpZip = File('${outputFile.path}.tmp.${DateTime.now().microsecondsSinceEpoch}');
    try {
      debugPrint('[BackupService] building backup zip in ${backupRoot.path}');
      await _writeBackupToDirectory(cards, backupRoot, settings);
      await outputFile.parent.create(recursive: true);
      final ok = await compute(
        _encodeZipDirectoryToFileWorker,
        _EncodeZipFileArgs(
          sourceDirPath: backupRoot.path,
          targetZipPath: tmpZip.path,
        ),
      );
      if (!ok || !await tmpZip.exists() || await tmpZip.length() <= 0) {
        return null;
      }
      if (Platform.isWindows && await outputFile.exists()) {
        await outputFile.delete();
      }
      await tmpZip.rename(outputFile.path);
      return outputFile;
    } catch (e) {
      debugPrint('[BackupService] buildBackupZipFile failed: $e');
      return null;
    } finally {
      try {
        if (await tmpZip.exists()) {
          await tmpZip.delete();
        }
      } catch (_) {}
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }

  static Future<File?> buildBackupZipToTempFile(
    List<AACCard> cards, {
    Map<String, dynamic>? settings,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final outFile = File(
      '${tempDir.path}/aac_backup_${DateTime.now().microsecondsSinceEpoch}.zip',
    );
    return buildBackupZipFile(cards, outputFile: outFile, settings: settings);
  }

  static Future<String?> buildBackupZipToAppDocs(
    List<AACCard> cards, {
    Map<String, dynamic>? settings,
  }) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final outFile = File('${docsDir.path}/aac_backup.zip');
    final built = await buildBackupZipFile(
      cards,
      outputFile: outFile,
      settings: settings,
    );
    if (built == null) return null;
    debugPrint('[BackupService] saved backup zip to app documents: ${built.path}');
    return built.path;
  }

  @visibleForTesting
  static Future<List<int>?> buildBackupZip(
    List<AACCard> cards, {
    Map<String, dynamic>? settings,
  }) async {
    final tempDir = await Directory.systemTemp.createTemp('aac_backup_bytes_');
    try {
      final outFile = File('${tempDir.path}/backup.zip');
      final built = await buildBackupZipFile(
        cards,
        outputFile: outFile,
        settings: settings,
      );
      if (built == null || !await built.exists()) return null;
      return await built.readAsBytes();
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  }

  @visibleForTesting
  static Future<String> saveZipToAppDocs(List<int> zipBytes) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final path = '${docsDir.path}/aac_backup.zip';
    await File(path).writeAsBytes(zipBytes, flush: true);
    debugPrint('[BackupService] saved backup zip to app documents: $path');
    return path;
  }

  static Future<int> getSdkVersion() async {
    if (!Platform.isAndroid) return 0;
    try {
      final sdk = await _channel.invokeMethod<int>('getSdkVersion');
      return sdk ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<String> sha256File(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  static Future<String?> createPreRestoreSafetySnapshot(
    List<AACCard> cards, {
    Map<String, dynamic>? settings,
    Directory? overrideDir,
  }) async {
    final dir = overrideDir ?? await getApplicationDocumentsDirectory();
    final finalPath = '${dir.path}/aac_pre_restore_backup.zip';
    final built = await buildBackupZipFile(
      cards,
      outputFile: File(finalPath),
      settings: settings,
    );
    if (built == null || !await built.exists() || await built.length() <= 0) {
      return null;
    }
    final verified = await inspectBackupZipFile(built);
    if (!verified.isValid) {
      try {
        await built.delete();
      } catch (_) {}
      return null;
    }
    return finalPath;
  }

  static Future<bool> _isCardPackageDir(Directory dir) async {
    final manifestFile = File('${dir.path}/manifest.json');
    if (!await manifestFile.exists()) return false;
    try {
      final decoded = jsonDecode(await manifestFile.readAsString());
      return decoded is Map && decoded['packageType'] == 'aac_card_package';
    } catch (_) {
      return false;
    }
  }

  static int _countFolders(List<AACCard> cards) {
    var count = 0;
    for (final c in cards) {
      if (c.isFolder || c.subCards.isNotEmpty) {
        count++;
      }
      count += _countFolders(c.subCards);
    }
    return count;
  }

  static Future<BackupPreviewInfo> inspectBackupZipFile(File zipFile) async {
    if (!await zipFile.exists()) {
      return const BackupPreviewInfo(
        topLevelCardCount: 0,
        totalCardCount: 0,
        folderCount: 0,
        hasSettings: false,
        mediaFileCount: 0,
        errorMessage: 'Selected backup file is empty.',
      );
    }
    final fileLen = await zipFile.length();
    if (fileLen <= 0) {
      return const BackupPreviewInfo(
        topLevelCardCount: 0,
        totalCardCount: 0,
        folderCount: 0,
        hasSettings: false,
        mediaFileCount: 0,
        errorMessage: 'Selected backup file is empty.',
      );
    }
    if (fileLen > maxBackupCompressedBytes) {
      return const BackupPreviewInfo(
        topLevelCardCount: 0,
        totalCardCount: 0,
        folderCount: 0,
        hasSettings: false,
        mediaFileCount: 0,
        errorMessage: 'Selected backup exceeds the 250 MB size limit.',
      );
    }

    try {
      final scan = await compute(
        _inspectZipFileWorker,
        _InspectZipFileArgs(
          zipPath: zipFile.path,
          compressedBytes: fileLen,
          maxUncompressedBytes: maxBackupUncompressedBytes,
          maxSingleEntryBytes: maxSingleEntryBytes,
          maxCardsJsonBytes: maxCardsJsonBytes,
          maxSettingsJsonBytes: maxSettingsJsonBytes,
          maxEntryCount: maxEntryCount,
          maxCompressionRatio: maxCompressionRatio,
        ),
      );
      if (scan.errorMessage != null) {
        return BackupPreviewInfo(
          topLevelCardCount: 0,
          totalCardCount: 0,
          folderCount: 0,
          hasSettings: false,
          mediaFileCount: 0,
          isCardPackage: scan.isCardPackage,
          errorMessage: scan.errorMessage,
        );
      }

      if (scan.cardsJsonRaw == null || scan.cardsJsonRaw!.trim().isEmpty) {
        return const BackupPreviewInfo(
          topLevelCardCount: 0,
          totalCardCount: 0,
          folderCount: 0,
          hasSettings: false,
          mediaFileCount: 0,
          errorMessage: 'Backup not found in selected file.',
        );
      }

      final decoded = jsonDecode(scan.cardsJsonRaw!);
      final List<dynamic> cardList = decoded is List
          ? decoded
          : (decoded is Map && decoded['cards'] is List
              ? decoded['cards'] as List<dynamic>
              : const []);
      final parsed = <AACCard>[];
      for (final item in cardList) {
        if (item is Map) {
          try {
            parsed.add(AACCard.fromJson(Map<String, dynamic>.from(item)));
          } catch (_) {}
        }
      }
      if (parsed.isEmpty || _hasEmptyOrCircularCards(parsed)) {
        return const BackupPreviewInfo(
          topLevelCardCount: 0,
          totalCardCount: 0,
          folderCount: 0,
          hasSettings: false,
          mediaFileCount: 0,
          errorMessage: 'Backup contains malformed or invalid card structure.',
        );
      }

      var hasSettings = false;
      if (scan.settingsJsonRaw != null && scan.settingsJsonRaw!.trim().isNotEmpty) {
        try {
          final decodedSettings = jsonDecode(scan.settingsJsonRaw!);
          hasSettings = decodedSettings is Map && decodedSettings.isNotEmpty;
        } catch (_) {}
      }

      return BackupPreviewInfo(
        topLevelCardCount: parsed.length,
        totalCardCount: CardStorageService.countCards(parsed),
        folderCount: _countFolders(parsed),
        hasSettings: hasSettings,
        mediaFileCount: scan.mediaFileCount,
      );
    } catch (_) {
      return const BackupPreviewInfo(
        topLevelCardCount: 0,
        totalCardCount: 0,
        folderCount: 0,
        hasSettings: false,
        mediaFileCount: 0,
        errorMessage: 'Invalid or corrupted backup ZIP file.',
      );
    }
  }

  @visibleForTesting
  static Future<BackupPreviewInfo> inspectBackupZipBytes(List<int> bytes) async {
    if (bytes.isEmpty) {
      return const BackupPreviewInfo(
        topLevelCardCount: 0,
        totalCardCount: 0,
        folderCount: 0,
        hasSettings: false,
        mediaFileCount: 0,
        errorMessage: 'Selected backup file is empty.',
      );
    }
    final tempDir = await Directory.systemTemp.createTemp('aac_backup_inspect_');
    try {
      final tmpFile = File('${tempDir.path}/inspect.zip');
      await tmpFile.writeAsBytes(bytes, flush: true);
      return await inspectBackupZipFile(tmpFile);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  }

  static Future<String?> saveFileToDownloads(
    String filePath,
    String fileName,
  ) async {
    try {
      return await _channel.invokeMethod<String>(
        'saveFileToDownloads',
        {
          'filePath': filePath,
          'fileName': fileName,
        },
      );
    } on PlatformException {
      return null;
    }
  }

  @visibleForTesting
  static Future<String?> saveBytesToDownloads(
    String fileName,
    List<int> bytes,
  ) async {
    try {
      return await _channel.invokeMethod<String>(
        'saveToDownloads',
        {
          'fileName': fileName,
          'bytes': Uint8List.fromList(bytes),
        },
      );
    } on PlatformException {
      return null;
    }
  }

  static Future<void> shareZipFile(
    String filePath, {
    String mimeType = 'application/zip',
    String chooserTitle = 'Share',
  }) async {
    if (Platform.isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('shareFile', {
          'filePath': filePath,
          'mimeType': mimeType,
          'title': chooserTitle,
        });
        if (ok == true) return;
      } catch (_) {
        // Fallback to share_plus if native channel is unavailable
      }
    }
    await Share.shareXFiles([XFile(filePath, mimeType: mimeType)]);
  }

  @visibleForTesting
  static Future<String?> saveZipToDownloads(List<int> zipBytes) =>
      saveBytesToDownloads('aac_backup.zip', zipBytes);

  static Future<List<AACCard>> restoreFromBackupDir(
    Directory backupDir,
  ) async {
    final manifestFile = File('${backupDir.path}/cards.json');
    if (!await manifestFile.exists()) {
      debugPrint('[BackupService] cards.json not found in ${backupDir.path}');
      return const <AACCard>[];
    }

    final raw = await manifestFile.readAsString();
    if (raw.trim().isEmpty) {
      debugPrint('[BackupService] cards.json is empty in ${backupDir.path}');
      return const <AACCard>[];
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (e) {
      debugPrint('[BackupService] failed to parse cards.json: $e');
      return const <AACCard>[];
    }

    final List<dynamic> cardList;
    if (decoded is List) {
      cardList = decoded;
    } else if (decoded is Map && decoded['cards'] is List) {
      cardList = decoded['cards'] as List<dynamic>;
    } else {
      debugPrint(
        '[BackupService] unexpected cards.json structure: ${decoded.runtimeType}',
      );
      return const <AACCard>[];
    }

    final restored = <AACCard>[];
    for (final item in cardList) {
      if (item is Map<String, dynamic>) {
        try {
          restored.add(AACCard.fromJson(item));
        } catch (e) {
          debugPrint('[BackupService] skipping invalid card entry: $e');
        }
      } else if (item is Map) {
        try {
          restored.add(AACCard.fromJson(Map<String, dynamic>.from(item)));
        } catch (e) {
          debugPrint('[BackupService] skipping invalid card entry: $e');
        }
      }
    }

    debugPrint(
      '[BackupService] restoring backup from ${backupDir.path}: '
      '${restored.length} top-level cards, '
      '${CardStorageService.countCards(restored)} total cards',
    );

    final backupRoot = backupDir.absolute.path.replaceAll('\\', '/');

    Future<String?> restoreMedia(String? relPath, String mediaType) async {
      if (relPath == null || relPath.isEmpty) return null;
      if (_isAssetPath(relPath)) return relPath;

      final normalizedRel = relPath.replaceAll('\\', '/');
      String? relativeLookup;
      if (normalizedRel.startsWith('/')) {
        // Absolute path from another device or prior installation.
        // Check if the file is present in the archive's files/ folder or root folder by its basename.
        final base = _basename(normalizedRel);
        if (await File('${backupDir.path}/files/$base').exists()) {
          relativeLookup = 'files/$base';
        } else if (await File('${backupDir.path}/$base').exists()) {
          relativeLookup = base;
        } else {
          debugPrint(
            '[BackupService] absolute path not found in backup archive: $relPath',
          );
          return null;
        }
      } else {
        relativeLookup = normalizedRel;
      }

      if (relativeLookup.startsWith('/') ||
          relativeLookup.split('/').any((seg) => seg == '..')) {
        debugPrint(
          '[BackupService] blocked path traversal in media path: $relativeLookup',
        );
        return null;
      }

      var sourceFile = File('${backupDir.path}/$relativeLookup');
      if (!await sourceFile.exists()) {
        final base = _basename(relativeLookup);
        final inFiles = File('${backupDir.path}/files/$base');
        if (await inFiles.exists()) {
          sourceFile = inFiles;
        }
      }

      final resolvedSource = sourceFile.absolute.path.replaceAll('\\', '/');
      if (resolvedSource != backupRoot &&
          !resolvedSource.startsWith('$backupRoot/')) {
        debugPrint(
          '[BackupService] blocked out-of-bounds media path: $resolvedSource',
        );
        return null;
      }

      if (!await sourceFile.exists() || await sourceFile.length() <= 0) {
        return null;
      }

      final base = _basename(sourceFile.path);
      final mediaDir = await CardStorageService.mediaDirectory(mediaType);
      final destPath = '${mediaDir.path}/$base';
      final sourceHash = await sha256File(sourceFile);
      var targetPath = destPath;
      var counter = 1;
      while (await File(targetPath).exists()) {
        final existingFile = File(targetPath);
        if (await sha256File(existingFile) == sourceHash) {
          targetPath = existingFile.path;
          break;
        }
        final dot = base.lastIndexOf('.');
        final name = dot == -1 ? base : base.substring(0, dot);
        final ext = dot == -1 ? '' : base.substring(dot);
        targetPath = '${mediaDir.path}/${name}_$counter$ext';
        counter++;
      }
      if (!await File(targetPath).exists()) {
        await sourceFile.copy(targetPath);
      }
      debugPrint(
        '[BackupService] restored $mediaType file: source=${sourceFile.path}, '
        'target=$targetPath',
      );
      return targetPath;
    }

    Future<void> fixCard(AACCard card) async {
      card.imagePath = await restoreMedia(card.imagePath, 'images');
      card.voicePath = await restoreMedia(card.voicePath, 'voices');
      for (final sub in card.subCards) {
        await fixCard(sub);
      }
    }

    for (final card in restored) {
      await fixCard(card);
    }

    return restored;
  }

  static Future<Map<String, dynamic>> _readSettings(
    Directory backupDir,
  ) async {
    final file = File('${backupDir.path}/settings.json');
    if (!await file.exists()) return {};
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        return decoded.cast<String, dynamic>();
      }
    } catch (_) {}
    return {};
  }

  static Future<BackupPayload> restoreFromZipFile(File zipFile) async {
    if (!await zipFile.exists()) {
      return const BackupPayload(
        cards: [],
        settings: {},
        errorMessage: 'Backup file does not exist.',
      );
    }
    final fileLen = await zipFile.length();
    if (fileLen <= 0) return const BackupPayload(cards: [], settings: {});
    if (fileLen > maxBackupCompressedBytes) {
      return const BackupPayload(
        cards: [],
        settings: {},
        errorMessage: 'Backup exceeds the 250 MB size limit.',
      );
    }

    final tempDir = await Directory.systemTemp.createTemp('aac_restore_');
    try {
      try {
        await compute(
          _extractZipFileWorker,
          _ExtractZipFileArgs(
            zipPath: zipFile.path,
            targetPath: tempDir.path,
            compressedBytes: fileLen,
            maxUncompressedBytes: maxBackupUncompressedBytes,
            maxSingleEntryBytes: maxSingleEntryBytes,
            maxEntryCount: maxEntryCount,
            maxCompressionRatio: maxCompressionRatio,
          ),
        );
      } catch (e) {
        debugPrint('[BackupService] failed to unpack zip file: $e');
        return const BackupPayload(
          cards: [],
          settings: {},
          errorMessage: 'Invalid or corrupted backup ZIP file.',
        );
      }
      if (await _isCardPackageDir(tempDir)) {
        debugPrint('[BackupService] rejected card package in full restore');
        return const BackupPayload(
          cards: [],
          settings: {},
          errorMessage:
              'This file is a shared card package (.sacc / .simpleaac.zip). Please use Import Shared Cards instead.',
        );
      }
      final directManifest = File('${tempDir.path}/cards.json');
      final nestedManifest = File('${tempDir.path}/AAC_Backup/cards.json');
      if (await directManifest.exists()) {
        final restored = await restoreFromBackupDir(tempDir);
        final settings = await _readSettings(tempDir);
        return _validatedRestorePayload(restored, settings);
      }
      if (await nestedManifest.exists()) {
        final dir = Directory('${tempDir.path}/AAC_Backup');
        final restored = await restoreFromBackupDir(dir);
        final settings = await _readSettings(dir);
        return _validatedRestorePayload(restored, settings);
      }

      // Check if archive contains a starter pack manifest
      File? starterManifest;
      final directStarter = File('${tempDir.path}/default_pack_manifest.json');
      if (await directStarter.exists()) {
        starterManifest = directStarter;
      } else {
        await for (final entity in tempDir.list(recursive: true)) {
          if (entity is File && entity.path.endsWith('default_pack_manifest.json')) {
            starterManifest = entity;
            break;
          }
        }
      }

      if (starterManifest != null) {
        final manifestRaw = await starterManifest.readAsString();
        final starterRoot = StarterPackService.buildStarterPack(jsonString: manifestRaw);
        return BackupPayload(cards: [starterRoot], settings: {});
      }

      return const BackupPayload(cards: [], settings: {});
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  }

  @visibleForTesting
  static Future<BackupPayload> restoreFromZipBytes(List<int> bytes) async {
    if (bytes.isEmpty) return const BackupPayload(cards: [], settings: {});
    final tempDir = await Directory.systemTemp.createTemp('aac_restore_bytes_');
    try {
      final tmpZip = File('${tempDir.path}/restore.zip');
      await tmpZip.writeAsBytes(bytes, flush: true);
      return await restoreFromZipFile(tmpZip);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  }

  static bool _hasEmptyOrCircularCards(List<AACCard> cards) {
    bool visit(AACCard card, Set<String> ancestors) {
      final id = card.id.trim();
      if (id.isEmpty || ancestors.contains(id)) return true;
      final next = Set<String>.from(ancestors)..add(id);
      for (final sub in card.subCards) {
        if (visit(sub, next)) return true;
      }
      return false;
    }

    for (final c in cards) {
      if (visit(c, const {})) return true;
    }
    return false;
  }

  static BackupPayload _validatedRestorePayload(
    List<AACCard> restored,
    Map<String, dynamic> settings,
  ) {
    if (restored.isEmpty || _hasEmptyOrCircularCards(restored)) {
      return const BackupPayload(
        cards: [],
        settings: {},
        errorMessage: 'Backup contains malformed or invalid card structure.',
      );
    }
    if (CardStorageService.hasDuplicateOrEmptyIds(restored)) {
      final additionsByParent = <String, List<String>>{};
      CardStorageService.repairDuplicateCardIdsInMemory(
        restored,
        visibleAdditionsByParent: additionsByParent,
      );
      final visRaw = settings['visibleCardIdsByParent'];
      if (visRaw is Map && additionsByParent.isNotEmpty) {
        for (final entry in additionsByParent.entries) {
          final existing = visRaw[entry.key];
          if (existing is List) {
            final set = existing.map((e) => e.toString()).toSet()
              ..addAll(entry.value);
            visRaw[entry.key] = set.toList();
          }
        }
      }
    }
    return BackupPayload(cards: restored, settings: settings);
  }

  static bool _isAssetPath(String path) {
    return path.startsWith('assets/');
  }
}

class _EncodeZipFileArgs {
  final String sourceDirPath;
  final String targetZipPath;

  const _EncodeZipFileArgs({
    required this.sourceDirPath,
    required this.targetZipPath,
  });
}

class _InspectZipFileArgs {
  final String zipPath;
  final int compressedBytes;
  final int maxUncompressedBytes;
  final int maxSingleEntryBytes;
  final int maxCardsJsonBytes;
  final int maxSettingsJsonBytes;
  final int maxEntryCount;
  final double maxCompressionRatio;

  const _InspectZipFileArgs({
    required this.zipPath,
    required this.compressedBytes,
    required this.maxUncompressedBytes,
    required this.maxSingleEntryBytes,
    required this.maxCardsJsonBytes,
    required this.maxSettingsJsonBytes,
    required this.maxEntryCount,
    required this.maxCompressionRatio,
  });
}

class _InspectZipResult {
  final bool isCardPackage;
  final int mediaFileCount;
  final String? cardsJsonRaw;
  final String? settingsJsonRaw;
  final String? errorMessage;

  const _InspectZipResult({
    this.isCardPackage = false,
    this.mediaFileCount = 0,
    this.cardsJsonRaw,
    this.settingsJsonRaw,
    this.errorMessage,
  });
}

class _ExtractZipFileArgs {
  final String zipPath;
  final String targetPath;
  final int compressedBytes;
  final int maxUncompressedBytes;
  final int maxSingleEntryBytes;
  final int maxEntryCount;
  final double maxCompressionRatio;

  const _ExtractZipFileArgs({
    required this.zipPath,
    required this.targetPath,
    required this.compressedBytes,
    required this.maxUncompressedBytes,
    required this.maxSingleEntryBytes,
    required this.maxEntryCount,
    required this.maxCompressionRatio,
  });
}

int _compressionLevelFor(String relPath) {
  final lower = relPath.toLowerCase();
  if (lower.endsWith('.webp') ||
      lower.endsWith('.png') ||
      lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.gif') ||
      lower.endsWith('.m4a') ||
      lower.endsWith('.mp3') ||
      lower.endsWith('.aac') ||
      lower.endsWith('.ogg')) {
    return ZipFileEncoder.STORE;
  }
  return ZipFileEncoder.GZIP;
}

Future<bool> _encodeZipDirectoryToFileWorker(_EncodeZipFileArgs args) async {
  final dir = Directory(args.sourceDirPath);
  final rootPath = dir.path.replaceAll('\\', '/');
  final encoder = ZipFileEncoder();
  encoder.create(args.targetZipPath);
  try {
    final entities = dir.listSync(recursive: true)
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final entity in entities) {
      if (entity is File) {
        final filePath = entity.path.replaceAll('\\', '/');
        final relPath = filePath.startsWith('$rootPath/')
            ? filePath.substring(rootPath.length + 1)
            : (filePath.startsWith(rootPath)
                ? filePath.substring(rootPath.length)
                : filePath);
        await encoder.addFile(entity, relPath, _compressionLevelFor(relPath));
      }
    }
  } finally {
    encoder.closeSync();
  }
  return true;
}

bool _isUnsafeEntryName(String rawName) {
  return rawName.isEmpty ||
      rawName.startsWith('/') ||
      rawName.contains(':') ||
      rawName.split('/').any((seg) => seg == '..');
}

String? _readSmallArchiveEntryAsString(
  ArchiveFile entry, {
  required int maxBytes,
}) {
  if (entry.size < 0 || entry.size > maxBytes) {
    throw const FormatException('Metadata entry exceeds safe size limit');
  }
  final out = OutputStream();
  try {
    entry.writeContent(out, freeMemory: true);
    final bytes = out.getBytes();
    if (bytes.length > maxBytes) {
      throw const FormatException('Metadata entry exceeds safe size limit');
    }
    return utf8.decode(bytes);
  } finally {
    out.clear();
    entry.clear();
  }
}

bool _hasZipMagicSync(String path) {
  try {
    final raf = File(path).openSync();
    try {
      final header = raf.readSync(4);
      if (header.length < 4) return false;
      return header[0] == 0x50 &&
          header[1] == 0x4B &&
          ((header[2] == 0x03 && header[3] == 0x04) ||
              (header[2] == 0x05 && header[3] == 0x06) ||
              (header[2] == 0x07 && header[3] == 0x08));
    } finally {
      raf.closeSync();
    }
  } catch (_) {
    return false;
  }
}

_InspectZipResult _inspectZipFileWorker(_InspectZipFileArgs args) {
  if (!_hasZipMagicSync(args.zipPath)) {
    return const _InspectZipResult(errorMessage: 'Selected file is not a valid Simple AAC backup (.simpleaac.zip or .sacc).');
  }
  final input = InputFileStream(args.zipPath);
  try {
    final archive = ZipDecoder().decodeBuffer(input);
    if (archive.isEmpty) {
      return const _InspectZipResult(errorMessage: 'Invalid or corrupted backup ZIP file.');
    }
    if (archive.length > args.maxEntryCount) {
      return const _InspectZipResult(errorMessage: 'Backup archive exceeds maximum entry limit.');
    }

    final seenEntries = <String>{};
    var totalDeclared = 0;
    var mediaCount = 0;
    String? cardsJsonRaw;
    String? settingsJsonRaw;

    for (final entry in archive) {
      if (entry.isSymbolicLink) {
        return const _InspectZipResult(errorMessage: 'Invalid or corrupted backup ZIP file.');
      }
      final rawName = entry.name.replaceAll('\\', '/');
      if (_isUnsafeEntryName(rawName) || !seenEntries.add(rawName)) {
        return const _InspectZipResult(errorMessage: 'Invalid or corrupted backup ZIP file.');
      }
      if (!entry.isFile) continue;

      if (entry.size < 0 ||
          entry.size > args.maxSingleEntryBytes ||
          totalDeclared + entry.size > args.maxUncompressedBytes) {
        return const _InspectZipResult(errorMessage: 'Backup archive exceeds safe size limit.');
      }
      totalDeclared += entry.size;
      if (args.compressedBytes > 0 &&
          (totalDeclared / args.compressedBytes) > args.maxCompressionRatio) {
        return const _InspectZipResult(errorMessage: 'Backup compression ratio exceeds safe threshold.');
      }

      if (rawName == 'manifest.json') {
        try {
          final manifestText = _readSmallArchiveEntryAsString(
            entry,
            maxBytes: args.maxSettingsJsonBytes,
          );
          if (manifestText != null) {
            final decoded = jsonDecode(manifestText);
            if (decoded is Map && decoded['packageType'] == 'aac_card_package') {
              return const _InspectZipResult(
                isCardPackage: true,
                errorMessage:
                    'This file is a shared card package (.simpleaac.zip). Use Import Shared Cards instead.',
              );
            }
          }
        } catch (_) {}
      } else if (rawName == 'cards.json' || rawName == 'AAC_Backup/cards.json') {
        cardsJsonRaw = _readSmallArchiveEntryAsString(
          entry,
          maxBytes: args.maxCardsJsonBytes,
        );
      } else if (rawName == 'settings.json' || rawName == 'AAC_Backup/settings.json') {
        try {
          settingsJsonRaw = _readSmallArchiveEntryAsString(
            entry,
            maxBytes: args.maxSettingsJsonBytes,
          );
        } catch (_) {}
      } else if (rawName.startsWith('files/') || rawName.startsWith('AAC_Backup/files/')) {
        mediaCount++;
      }
    }

    return _InspectZipResult(
      mediaFileCount: mediaCount,
      cardsJsonRaw: cardsJsonRaw,
      settingsJsonRaw: settingsJsonRaw,
    );
  } finally {
    input.closeSync();
  }
}

void _extractZipFileWorker(_ExtractZipFileArgs args) {
  if (!_hasZipMagicSync(args.zipPath)) {
    throw const FormatException('Selected file is not a valid backup archive');
  }
  final target = Directory(args.targetPath);
  final targetRoot = target.absolute.path.replaceAll('\\', '/');
  final input = InputFileStream(args.zipPath);
  try {
    final archive = ZipDecoder().decodeBuffer(input);
    if (archive.isEmpty) {
      throw const FormatException('Backup archive is empty');
    }
    if (archive.length > args.maxEntryCount) {
      throw const FormatException('Backup archive exceeds maximum entry limit');
    }
    final seenEntries = <String>{};
    var totalDeclared = 0;
    var totalExtracted = 0;

    for (final file in archive) {
      if (file.isSymbolicLink) {
        throw const FormatException('Unsupported archive entry');
      }
      final rawName = file.name.replaceAll('\\', '/');
      if (_isUnsafeEntryName(rawName)) {
        continue;
      }
      if (!seenEntries.add(rawName)) {
        throw const FormatException('Duplicate archive entry');
      }
      final outPath = '${target.path}/$rawName';
      final resolvedOut = File(outPath).absolute.path.replaceAll('\\', '/');
      if (resolvedOut != targetRoot && !resolvedOut.startsWith('$targetRoot/')) {
        continue;
      }
      if (file.isFile) {
        if (file.size < 0 ||
            file.size > args.maxSingleEntryBytes ||
            totalDeclared + file.size > args.maxUncompressedBytes) {
          throw const FormatException('Backup archive exceeds safe uncompressed limit');
        }
        totalDeclared += file.size;
        if (args.compressedBytes > 0 &&
            (totalDeclared / args.compressedBytes) > args.maxCompressionRatio) {
          throw const FormatException('Backup compression ratio exceeds safe threshold');
        }
        final outFile = File(outPath);
        outFile.parent.createSync(recursive: true);
        final outStream = OutputFileStream(outFile.path);
        try {
          file.writeContent(outStream, freeMemory: true);
        } finally {
          outStream.closeSync();
          file.clear();
        }
        final actualLen = outFile.lengthSync();
        if (actualLen > args.maxSingleEntryBytes) {
          outFile.deleteSync();
          throw const FormatException('Extracted entry exceeds single-file limit');
        }
        totalExtracted += actualLen;
        if (totalExtracted > args.maxUncompressedBytes) {
          outFile.deleteSync();
          throw const FormatException('Backup archive exceeds safe uncompressed limit');
        }
        if (args.compressedBytes > 0 &&
            (totalExtracted / args.compressedBytes) > args.maxCompressionRatio) {
          outFile.deleteSync();
          throw const FormatException('Backup compression ratio exceeds safe threshold');
        }
      } else {
        Directory(outPath).createSync(recursive: true);
      }
    }
  } finally {
    input.closeSync();
  }
}
