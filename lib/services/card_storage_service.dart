import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/aac_card_model.dart';
import 'starter_pack_service.dart';

class CardStorageService {
  static const int defaultCatalogVersion = 11;

  static const String _cardsFileName = 'aac_cards_v1.json';
  static const String _cardsBackupFileName = 'aac_cards_v1.json.bak';
  static const String _legacyCardsKey = 'cards';
  static const String _hasSeededDefaultsKey = 'hasSeededDefaultCards';
  static const String _seededDefaultVersionKey = 'seededDefaultCardsVersion';

  @visibleForTesting
  static Future<Directory> Function()? docsDirectoryOverride;

  @visibleForTesting
  static void resetTestHooks() {
    docsDirectoryOverride = null;
    _cachedDocsDir = null;
  }

  static Directory? _cachedDocsDir;

  static Future<Directory> _getDocsDirectory() async {
    final override = docsDirectoryOverride;
    if (override != null) return override();
    return _cachedDocsDir ??= await getApplicationDocumentsDirectory();
  }

  static String _join(String parent, String child) {
    return '$parent${Platform.pathSeparator}$child';
  }

  static Future<File> _cardsFile(Directory docsDir) async {
    return File(_join(docsDir.path, _cardsFileName));
  }

  static Future<File> _cardsBackupFile(Directory docsDir) async {
    return File(_join(docsDir.path, _cardsBackupFileName));
  }

  static int countCards(List<AACCard> cards) {
    var count = 0;
    for (final card in cards) {
      count++;
      count += countCards(card.subCards);
    }
    return count;
  }

  static AACCard _cloneCard(AACCard card) {
    return AACCard.fromJson(card.toJson());
  }

  static Future<List<AACCard>> loadCards({
    List<AACCard> defaultCards = const [],
    List<AACCard> Function()? defaultCardsBuilder,
  }) async {
    List<AACCard>? cachedDefaults;
    List<AACCard> resolvedDefaults() =>
        cachedDefaults ??= (defaultCardsBuilder != null ? defaultCardsBuilder() : defaultCards);

    final initResults = await Future.wait<dynamic>([
      SharedPreferences.getInstance(),
      _getDocsDirectory(),
    ]);
    final prefs = initResults[0] as SharedPreferences;
    final docsDir = initResults[1] as Directory;
    final file = await _cardsFile(docsDir);
    final backupFile = await _cardsBackupFile(docsDir);
    final tmpFile = File('${file.path}.tmp');
    final hasSeeded = prefs.getBool(_hasSeededDefaultsKey) ?? false;
    final seededVersion = prefs.getInt(_seededDefaultVersionKey);

    // 1. Primary file read
    final primaryCards = await _readCardsFile(file, source: 'primary');
    if (primaryCards != null) {
      if (hasDuplicateOrEmptyIds(primaryCards)) {
        await repairDuplicateCardIdsOnDisk(
          primaryCards,
          prefs: prefs,
          cardsFile: file,
          backupFile: backupFile,
        );
      }
      final needsMigration =
          !hasSeeded || (seededVersion ?? 0) < defaultCatalogVersion;
      if (!needsMigration) {
        debugPrint(
          '[CardStorage] fast-loaded ${primaryCards.length} top-level cards from ${file.path}',
        );
        return primaryCards;
      }

      final defaults = resolvedDefaults();
      final cards = await _applyDefaultCatalogMigration(
        primaryCards,
        defaults,
        prefs,
        file,
        backupFile,
      );
      final seedCatalogChanged = _normalizeSeedCatalog(
        cards,
        defaults,
      );
      final mediaChanged = await _migrateMediaFilesToDocuments(
        cards,
        docsPath: docsDir.path,
      );
      if (seedCatalogChanged || mediaChanged) {
        await _writeCardsFile(file, backupFile, cards);
      }
      await _markSeeded(prefs);
      await _syncLegacyCards(prefs, cards);
      debugPrint(
        '[CardStorage] loaded ${cards.length} top-level cards '
        '(${countCards(cards)} total) from ${file.path}',
      );
      return cards;
    }

    // 2. Backup file recovery
    final backupCards = await _readCardsFile(backupFile, source: 'backup');
    if (backupCards != null) {
      final defaults = resolvedDefaults();
      _mergeMissingDefaults(backupCards, defaults);
      _normalizeSeedCatalog(backupCards, defaults);
      await _migrateMediaFilesToDocuments(backupCards);
      await _writeCardsFile(file, backupFile, backupCards);
      await _markSeeded(prefs);
      await _syncLegacyCards(prefs, backupCards);
      debugPrint(
        '[CardStorage] recovered ${backupCards.length} top-level cards '
        '(${countCards(backupCards)} total) from backup',
      );
      return backupCards;
    }

    // 3. Pending .tmp write-swap recovery
    if (await tmpFile.exists() && (await tmpFile.length()) > 0) {
      final tmpCards = await _readCardsFile(tmpFile, source: 'temp');
      if (tmpCards != null) {
        final defaults = resolvedDefaults();
        _mergeMissingDefaults(tmpCards, defaults);
        _normalizeSeedCatalog(tmpCards, defaults);
        await _migrateMediaFilesToDocuments(tmpCards);
        await _writeCardsFile(file, backupFile, tmpCards);
        await _markSeeded(prefs);
        await _syncLegacyCards(prefs, tmpCards);
        debugPrint(
          '[CardStorage] recovered ${tmpCards.length} top-level cards '
          '(${countCards(tmpCards)} total) from pending .tmp file',
        );
        return tmpCards;
      }
    }

    // 4. Legacy SharedPreferences recovery
    final legacyCards = _readLegacyPrefsCards(prefs);
    if (legacyCards != null) {
      final defaults = resolvedDefaults();
      _mergeMissingDefaults(legacyCards, defaults);
      _normalizeSeedCatalog(legacyCards, defaults);
      await _migrateMediaFilesToDocuments(legacyCards);
      await _writeCardsFile(file, backupFile, legacyCards);
      await _markSeeded(prefs);
      await _syncLegacyCards(prefs, legacyCards);
      debugPrint(
        '[CardStorage] migrated ${legacyCards.length} top-level cards '
        '(${countCards(legacyCards)} total) from SharedPreferences key '
        '"$_legacyCardsKey" to ${file.path}',
      );
      return legacyCards;
    }

    // 5. Corrupt file detection, quarantine & salvage
    final fileExisted = await file.exists();
    final backupExisted = await backupFile.exists();
    final tmpExisted = await tmpFile.exists();

    if (fileExisted || backupExisted || tmpExisted) {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      debugPrint(
        '[CardStorage] CRITICAL: Card store exists on disk but failed to parse. '
        'Quarantining and attempting heuristic salvage...',
      );
      if (fileExisted) {
        try {
          await file.copy('${file.path}.corrupt_$timestamp');
        } catch (_) {}
      }
      if (backupExisted) {
        try {
          await backupFile.copy('${backupFile.path}.corrupt_$timestamp');
        } catch (_) {}
      }

      final salvaged =
          (fileExisted ? await _salvageCardsFromCorruptFile(file) : null) ??
              (backupExisted
                  ? await _salvageCardsFromCorruptFile(backupFile)
                  : null) ??
              (tmpExisted ? await _salvageCardsFromCorruptFile(tmpFile) : null);

      if (salvaged != null && salvaged.isNotEmpty) {
        debugPrint(
          '[CardStorage] successfully salvaged ${salvaged.length} top-level '
          'cards from corrupted storage',
        );
        final defaults = resolvedDefaults();
        _mergeMissingDefaults(salvaged, defaults);
        _normalizeSeedCatalog(salvaged, defaults);
        await _writeCardsFile(file, backupFile, salvaged);
        await _markSeeded(prefs);
        await _syncLegacyCards(prefs, salvaged);
        return salvaged;
      }

      // If salvage could not recover cards, DO NOT wipe files with []!
      // Provide defaults in memory for emergency communication so the user is not locked out,
      // while preserving physical disk files for manual recovery.
      debugPrint(
        '[CardStorage] WARNING: Storage corrupted and unsalvageable. '
        'Providing default cards in-memory without wiping corrupt files on disk',
      );
      return resolvedDefaults().map(_cloneCard).toList();
    }

    // 6. Clean state: files never existed
    if (hasSeeded) {
      debugPrint(
        '[CardStorage] defaults were already seeded and no store exists on disk; '
        'returning an empty list',
      );
      const emptyCards = <AACCard>[];
      await _writeCardsFile(file, backupFile, emptyCards);
      await _syncLegacyCards(prefs, emptyCards);
      return emptyCards;
    }

    final seededCards = resolvedDefaults().map(_cloneCard).toList();
    await _writeCardsFile(file, backupFile, seededCards);
    await _markSeeded(prefs);
    await _syncLegacyCards(prefs, seededCards);
    debugPrint(
      '[CardStorage] first launch seed wrote ${seededCards.length} '
      'top-level cards (${countCards(seededCards)} total) to ${file.path}',
    );
    return seededCards;
  }

  static Future<void> _saveQueue = Future<void>.value();

  static Future<void> saveCards(List<AACCard> cards) {
    // Serialize file writes so rapid card edits/imports cannot race on the .tmp swap.
    final next = _saveQueue.catchError((_) {}).then((_) => _saveCardsSerial(cards));
    _saveQueue = next;
    return next;
  }

  static Future<void> _saveCardsSerial(List<AACCard> cards) async {
    final prefs = await SharedPreferences.getInstance();
    final docsDir = await _getDocsDirectory();
    final file = await _cardsFile(docsDir);
    final backupFile = await _cardsBackupFile(docsDir);

    debugPrint(
      '[CardStorage] saving ${cards.length} top-level cards '
      '(${countCards(cards)} total) to ${file.path}',
    );

    await _migrateMediaFilesToDocuments(cards, docsPath: docsDir.path);
    await _writeCardsFile(file, backupFile, cards);
    await _markSeeded(prefs);
    await _syncLegacyCards(prefs, cards);

    debugPrint('[CardStorage] save complete: ${file.path}');
  }

  static Future<Directory> mediaDirectory(String mediaType) async {
    final docsDir = await _getDocsDirectory();
    final mediaDir =
        Directory(_join(_join(docsDir.path, 'aac_media'), mediaType));
    if (!mediaDir.existsSync()) {
      mediaDir.createSync(recursive: true);
    }
    return mediaDir;
  }

  static int _mediaCounter = 0;

  static Future<String> persistMediaFile(
    String sourcePath, {
    required String cardId,
    required String mediaType,
  }) async {
    final sourceFile = File(sourcePath);
    if (!sourceFile.existsSync()) {
      throw FileSystemException('Source media file not found', sourcePath);
    }
    if (sourceFile.lengthSync() <= 0) {
      throw FileSystemException('Source media file is empty', sourcePath);
    }

    final docsDir = await _getDocsDirectory();
    if (_isInsideDirectory(sourcePath, docsDir.path)) {
      debugPrint(
        '[CardStorage] $mediaType file already in app documents: $sourcePath',
      );
      return sourcePath;
    }

    final mediaDir = await mediaDirectory(mediaType);
    final safeId = _safeFileComponent(cardId);
    final extension =
        _extension(sourcePath, fallback: mediaType == 'images' ? '.jpg' : '');
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    var fileName =
        '${mediaType}_${safeId}_${timestamp}_${_mediaCounter++}$extension';
    var targetPath = _join(mediaDir.path, fileName);
    while (File(targetPath).existsSync()) {
      fileName =
          '${mediaType}_${safeId}_${timestamp}_${_mediaCounter++}$extension';
      targetPath = _join(mediaDir.path, fileName);
    }

    sourceFile.copySync(targetPath);
    debugPrint(
      '[CardStorage] persisted $mediaType file: source=$sourcePath, '
      'target=$targetPath',
    );
    return targetPath;
  }

  static Future<String?> copyMediaFile(
    String sourcePath, {
    required String cardId,
    required String mediaType,
  }) async {
    if (sourcePath.isEmpty) return sourcePath;
    if (sourcePath.startsWith('assets/') ||
        sourcePath.startsWith('http://') ||
        sourcePath.startsWith('https://')) {
      return sourcePath;
    }

    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      debugPrint(
        '[CardStorage] copyMediaFile: source does not exist: $sourcePath',
      );
      return sourcePath;
    }

    try {
      final mediaDir = await mediaDirectory(mediaType);
      final safeId = _safeFileComponent(cardId);
      final extension = _extension(
        sourcePath,
        fallback: mediaType == 'images'
            ? '.jpg'
            : (mediaType == 'voices' ? '.m4a' : ''),
      );
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      var fileName =
          '${mediaType}_${safeId}_${timestamp}_${_mediaCounter++}$extension';
      var targetPath = _join(mediaDir.path, fileName);
      while (await File(targetPath).exists()) {
        fileName =
            '${mediaType}_${safeId}_${timestamp}_${_mediaCounter++}$extension';
        targetPath = _join(mediaDir.path, fileName);
      }

      await sourceFile.copy(targetPath);
      debugPrint(
        '[CardStorage] duplicated $mediaType file: source=$sourcePath, '
        'target=$targetPath',
      );
      return targetPath;
    } catch (e) {
      debugPrint('[CardStorage] failed to duplicate media file: $e');
      return sourcePath;
    }
  }

  static Future<bool> _migrateMediaFilesToDocuments(
    List<AACCard> cards, {
    String? docsPath,
  }) async {
    final resolvedDocsPath = docsPath ?? (await _getDocsDirectory()).path;
    var changed = false;
    for (final card in cards) {
      changed =
          await _migrateCardMediaFiles(card, resolvedDocsPath) || changed;
    }
    if (changed) {
      debugPrint('[CardStorage] migrated media paths into app documents');
    }
    return changed;
  }

  static bool _normalizeSeedCatalog(
    List<AACCard> cards,
    List<AACCard> defaultCards,
  ) {
    if (defaultCards.isEmpty) return false;

    final defaultsById = _indexDefaultsById(defaultCards);
    var changed = _migrateDeprecatedSeedCards(cards, defaultsById);
    changed = _normalizeKnownSeedCards(cards, defaultsById) || changed;
    return changed;
  }

  static Map<String, AACCard> _indexDefaultsById(List<AACCard> defaultCards) {
    final indexed = <String, AACCard>{};

    void visit(AACCard card) {
      indexed[card.id] = card;
      for (final subCard in card.subCards) {
        visit(subCard);
      }
    }

    for (final card in defaultCards) {
      visit(card);
    }
    return indexed;
  }

  static bool _migrateDeprecatedSeedCards(
    List<AACCard> cards,
    Map<String, AACCard> defaultsById,
  ) {
    final more = _findDirectChild(cards, 'seed_more');
    if (more == null) {
      final removedRotation =
          _removeDirectChild(cards, 'seed_rotation_turn_change') != null;
      final removedBlocks =
          _removeDirectChild(cards, 'seed_blocks_toys_play') != null;
      if (removedRotation || removedBlocks) {
        debugPrint(
          '[CardStorage] removed deprecated seed cards without reseeding More',
        );
      }
      return removedRotation || removedBlocks;
    }

    var changed = false;
    changed = _replaceDeprecatedSeed(
          cards,
          more,
          deprecatedId: 'seed_rotation_turn_change',
          replacement: defaultsById['seed_good'],
        ) ||
        changed;
    changed = _replaceDeprecatedSeed(
          cards,
          more,
          deprecatedId: 'seed_blocks_toys_play',
          replacement: defaultsById['seed_play'],
        ) ||
        changed;
    changed = _moveTopLevelSeedUnderMore(
          cards,
          more,
          seedId: 'seed_good',
        ) ||
        changed;
    changed = _moveTopLevelSeedUnderMore(
          cards,
          more,
          seedId: 'seed_play',
        ) ||
        changed;
    return changed;
  }

  static bool _replaceDeprecatedSeed(
    List<AACCard> cards,
    AACCard more, {
    required String deprecatedId,
    required AACCard? replacement,
  }) {
    final removed = _removeDirectChild(cards, deprecatedId);
    if (removed == null) return false;

    if (replacement != null &&
        _findDirectChild(more.subCards, replacement.id) == null) {
      more.subCards.add(_cloneCard(replacement));
    }
    debugPrint(
      '[CardStorage] removed deprecated seed card $deprecatedId '
      'and migrated it to ${replacement?.id ?? 'no replacement'}',
    );
    return true;
  }

  static bool _moveTopLevelSeedUnderMore(
    List<AACCard> cards,
    AACCard more, {
    required String seedId,
  }) {
    final stray = _removeDirectChild(cards, seedId);
    if (stray == null) return false;

    if (_findDirectChild(more.subCards, seedId) == null) {
      more.subCards.add(stray);
      debugPrint('[CardStorage] moved $seedId under seed_more');
    } else {
      debugPrint('[CardStorage] removed duplicate top-level $seedId');
    }
    return true;
  }

  static AACCard? _removeDirectChild(List<AACCard> cards, String id) {
    for (var i = 0; i < cards.length; i++) {
      if (cards[i].id == id) {
        return cards.removeAt(i);
      }
    }
    return null;
  }

  static bool _normalizeKnownSeedCards(
    List<AACCard> cards,
    Map<String, AACCard> defaultsById,
  ) {
    var changed = false;
    for (final card in cards) {
      final defaultCard = defaultsById[card.id];
      if (defaultCard != null) {
        changed = _normalizeSeedCardData(card, defaultCard) || changed;
      }
      changed =
          _normalizeKnownSeedCards(card.subCards, defaultsById) || changed;
    }
    return changed;
  }

  static bool _normalizeSeedCardData(AACCard card, AACCard defaultCard) {
    var changed = false;

    if (_shouldRefreshSeedText(
        card.id, 'label', card.label, defaultCard.label)) {
      card.label = defaultCard.label;
      changed = true;
    }
    if (_shouldRefreshSeedText(
      card.id,
      'labelSinhala',
      card.labelSinhala,
      defaultCard.labelSinhala,
      localized: true,
    )) {
      card.labelSinhala = defaultCard.labelSinhala;
      changed = true;
    }
    if (_shouldRefreshSeedText(
      card.id,
      'labelTamil',
      card.labelTamil,
      defaultCard.labelTamil,
      localized: true,
    )) {
      card.labelTamil = defaultCard.labelTamil;
      changed = true;
    }

    if (_shouldRefreshSeedImage(card.id, card.imagePath, defaultCard.imagePath)) {
      card.imagePath = defaultCard.imagePath;
      changed = true;
      debugPrint(
        '[CardStorage] refreshed bundled seed image path for ${card.id} to ${defaultCard.imagePath}',
      );
    }

    if (_shouldRefreshCategoryFolderColor(card.id, card.colorValue, defaultCard.colorValue)) {
      card.colorValue = defaultCard.colorValue;
      changed = true;
      debugPrint(
        '[CardStorage] harmonized category folder color for ${card.id} to ${defaultCard.colorValue}',
      );
    }

    final harmonizedSeedColor = StarterPackService.harmonizedSeedColors[card.id];
    if (harmonizedSeedColor != null &&
        (card.colorValue == defaultCard.colorValue ||
            StarterPackService.legacySeedColorValues.contains(card.colorValue))) {
      if (card.colorValue != harmonizedSeedColor) {
        card.colorValue = harmonizedSeedColor;
        changed = true;
        debugPrint('[CardStorage] updated ${card.id} color to harmonized $harmonizedSeedColor');
      }
    }

    if (card.id == 'seed_happy' && card.colorValue == 0xFF81D4FA) {
      card.colorValue = defaultCard.colorValue;
      changed = true;
      debugPrint('[CardStorage] updated seed_happy color to match child art');
    }

    if (card.id == 'seed_more' && card.type != defaultCard.type) {
      card.type = defaultCard.type;
      changed = true;
      debugPrint('[CardStorage] normalized seed_more as folder navigation');
    }

    if (defaultCard.subCards.isNotEmpty) {
      changed =
          _mergeMissingDefaults(card.subCards, defaultCard.subCards) || changed;
    }

    if (changed) {
      debugPrint('[CardStorage] normalized seed data for ${card.id}');
    }
    return changed;
  }

  static bool _shouldRefreshSeedText(
    String cardId,
    String field,
    String? current,
    String? desired, {
    bool localized = false,
  }) {
    if (desired == null || desired.isEmpty) return false;

    final value = current?.trim() ?? '';
    if (value.isEmpty) return true;
    if (value == desired) return false;
    if (_previousSeedTextValues(cardId, field).contains(value)) return true;
    if (localized && _looksCorruptLocalizedText(value)) return true;
    return false;
  }

  static const Set<String> _legacySeedImages = {
    'assets/images/seed/hello.png',
    'assets/images/seed/happy.png',
    'assets/images/seed/sad.png',
    'assets/images/seed/angry.png',
    'assets/images/seed/blocks.png',
    'assets/images/seed/good.png',
    'assets/images/seed/play.png',
  };

  static const Map<String, String> _mistakenStarterPackSeedImages = {
    'seed_hello': 'assets/images/starter_pack_v8/basic_words_hello.webp',
    'seed_happy': 'assets/images/starter_pack_v8/feelings_happy.webp',
    'seed_sad': 'assets/images/starter_pack_v8/feelings_sad.webp',
    'seed_angry': 'assets/images/starter_pack_v8/feelings_angry.webp',
    'seed_more': 'assets/images/starter_pack_v8/basic_words_more.webp',
  };

  static const Map<String, String> _stickmanV2HomeImages = {
    'seed_hello': 'assets/images/seed_v2/hello.webp',
    'seed_happy': 'assets/images/seed_v2/happy.webp',
    'seed_sad': 'assets/images/seed_v2/sad.webp',
    'seed_angry': 'assets/images/seed_v2/angry.webp',
  };

  static bool _shouldRefreshSeedImage(
    String cardId,
    String? current,
    String? desired,
  ) {
    if (desired == null || desired.isEmpty) return false;
    if (current == null || current.isEmpty) return true;
    if (current == desired) return false;
    // Restore child-style illustrations for Home cards if currently pointing to stickman v2
    final stickman = _stickmanV2HomeImages[cardId];
    if (stickman != null && current == stickman) {
      return true;
    }
    // Restore original stick-figure seed cards that were either on legacy PNG or mistakenly migrated to starter_pack_v8
    if (_legacySeedImages.contains(current)) {
      return true;
    }
    final mistaken = _mistakenStarterPackSeedImages[cardId];
    if (mistaken != null && current == mistaken) {
      return true;
    }
    return false;
  }

  static const Map<String, int> _mismatchedStarterPackCategoryColors = {
    'simpleaac.starter.v2.family': 0xFFFFF1CE,
    'simpleaac.starter.v2.personal_care': 0xFFD1F2E8,
    'simpleaac.starter.v2.feelings': 0xFFFFE3E7,
    'simpleaac.starter.v2.activities': 0xFFE6E3FF,
    'simpleaac.starter.v2.drinks': 0xFFD5EFFF,
  };

  static bool _shouldRefreshCategoryFolderColor(
    String cardId,
    int currentColor,
    int desiredColor,
  ) {
    if (currentColor == desiredColor) return false;
    final mismatched = _mismatchedStarterPackCategoryColors[cardId];
    return mismatched != null && currentColor == mismatched;
  }

  static Set<String> _previousSeedTextValues(String cardId, String field) {
    if (field == 'label') {
      return switch (cardId) {
        'seed_sad' => {'sad'},
        'seed_good' => {'Rotation/Turn/Change'},
        'seed_play' => {'Blocks/Toys/Play'},
        _ => const <String>{},
      };
    }
    return const <String>{};
  }

  static bool _looksCorruptLocalizedText(String value) {
    return value.contains('?') ||
        value.runes.any(
          (codePoint) =>
              codePoint == 0x00C3 ||
              codePoint == 0x00C2 ||
              codePoint == 0x00E0 ||
              codePoint == 0xFFFD,
        );
  }

  static Future<bool> _migrateCardMediaFiles(
    AACCard card,
    String docsPath,
  ) async {
    var changed = false;

    final imagePath = await _migrateOneMediaPath(
      card.imagePath,
      cardId: card.id,
      mediaType: 'images',
      docsPath: docsPath,
    );
    if (imagePath != card.imagePath) {
      card.imagePath = imagePath;
      changed = true;
    }

    final voicePath = await _migrateOneMediaPath(
      card.voicePath,
      cardId: card.id,
      mediaType: 'voices',
      docsPath: docsPath,
    );
    if (voicePath != card.voicePath) {
      card.voicePath = voicePath;
      changed = true;
    }

    for (final subCard in card.subCards) {
      changed = await _migrateCardMediaFiles(subCard, docsPath) || changed;
    }
    return changed;
  }

  static Future<String?> _migrateOneMediaPath(
    String? sourcePath, {
    required String cardId,
    required String mediaType,
    required String docsPath,
  }) async {
    if (sourcePath == null || sourcePath.isEmpty) return sourcePath;
    if (isAssetImagePath(sourcePath) ||
        _isInsideDirectory(sourcePath, docsPath)) {
      return sourcePath;
    }

    if (!await File(sourcePath).exists()) {
      debugPrint(
        '[CardStorage] media path is outside documents and missing: '
        'cardId=$cardId, type=$mediaType, path=$sourcePath',
      );
      return sourcePath;
    }

    return persistMediaFile(
      sourcePath,
      cardId: cardId,
      mediaType: mediaType,
    );
  }

  static Future<List<AACCard>?> _readCardsFile(
    File file, {
    required String source,
  }) async {
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        debugPrint('[CardStorage] $source card file is empty: ${file.path}');
        return null;
      }

      final decoded = jsonDecode(raw);
      final List<dynamic> cardJson;
      if (decoded is List) {
        cardJson = decoded;
      } else if (decoded is Map && decoded['cards'] is List) {
        cardJson = decoded['cards'] as List<dynamic>;
      } else {
        throw const FormatException('Unexpected card storage shape');
      }

      final cards = cardJson
          .whereType<Map>()
          .map((card) => AACCard.fromJson(Map<String, dynamic>.from(card)))
          .toList();
      debugPrint(
        '[CardStorage] decoded ${cards.length} top-level cards '
        '(${countCards(cards)} total) from $source file ${file.path}',
      );
      return cards;
    } catch (error, stackTrace) {
      debugPrint(
        '[CardStorage] failed to read $source card file ${file.path}: $error',
      );
      debugPrint(stackTrace.toString());
      return null;
    }
  }

  static List<AACCard>? _readLegacyPrefsCards(SharedPreferences prefs) {
    final raw = prefs.getString(_legacyCardsKey);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      final cards = decoded
          .whereType<Map>()
          .map((card) => AACCard.fromJson(Map<String, dynamic>.from(card)))
          .toList();
      debugPrint(
        '[CardStorage] decoded ${cards.length} legacy SharedPreferences '
        'top-level cards (${countCards(cards)} total)',
      );
      return cards;
    } catch (error, stackTrace) {
      debugPrint('[CardStorage] failed to decode legacy cards: $error');
      debugPrint(stackTrace.toString());
      return null;
    }
  }

  static Future<void> _writeCardsFile(
    File file,
    File backupFile,
    List<AACCard> cards,
  ) async {
    await file.parent.create(recursive: true);

    // Only update backup from primary if primary file exists and has non-trivial content
    if (await file.exists() && (await file.length()) > 10) {
      try {
        await file.copy(backupFile.path);
        debugPrint('[CardStorage] updated card backup: ${backupFile.path}');
      } catch (e) {
        debugPrint('[CardStorage] warning: failed to update backup file: $e');
      }
    }

    final tempFile = File('${file.path}.tmp');
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'savedAt': DateTime.now().toIso8601String(),
      'cards': cards.map((card) => card.toJson()).toList(),
    };

    await tempFile.writeAsString(jsonEncode(payload), flush: true);
    if (!await tempFile.exists() || (await tempFile.length()) <= 0) {
      throw const FileSystemException('Failed to write valid temp cards file');
    }

    if (Platform.isWindows && await file.exists()) {
      await file.delete();
    }
    await tempFile.rename(file.path);
  }

  static Future<List<AACCard>?> _salvageCardsFromCorruptFile(File file) async {
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;

      // 1. Try appending trailing closures for truncated JSON
      for (final suffix in const [']}', '}]}', '"}]}', '"]}}', '}']) {
        try {
          final decoded = jsonDecode(raw + suffix);
          if (decoded is Map && decoded['cards'] is List) {
            final cards = (decoded['cards'] as List)
                .whereType<Map>()
                .map((c) => AACCard.fromJson(Map<String, dynamic>.from(c)))
                .toList();
            if (cards.isNotEmpty) {
              debugPrint(
                '[CardStorage] successfully salvaged ${cards.length} cards '
                'from ${file.path} via suffix repair',
              );
              return cards;
            }
          }
        } catch (_) {}
      }

      // 2. Try regex extraction of individual card objects: {"id":...}
      final cardRegex = RegExp(r'\{[^{}]*"id"\s*:\s*"[^"]+"[^{}]*\}');
      final matches = cardRegex.allMatches(raw);
      final salvaged = <AACCard>[];
      for (final match in matches) {
        try {
          final snippet = match.group(0);
          if (snippet != null) {
            final decoded = jsonDecode(snippet);
            if (decoded is Map &&
                decoded.containsKey('id') &&
                decoded.containsKey('label')) {
              salvaged.add(AACCard.fromJson(Map<String, dynamic>.from(decoded)));
            }
          }
        } catch (_) {}
      }
      if (salvaged.isNotEmpty) {
        debugPrint(
          '[CardStorage] successfully salvaged ${salvaged.length} individual '
          'cards from ${file.path} via regex recovery',
        );
        return salvaged;
      }
    } catch (e) {
      debugPrint('[CardStorage] salvage attempt encountered error: $e');
    }
    return null;
  }

  static Future<void> _markSeeded(SharedPreferences prefs) async {
    await prefs.setBool(_hasSeededDefaultsKey, true);
    await prefs.setInt(_seededDefaultVersionKey, defaultCatalogVersion);
  }

  static Future<void> _syncLegacyCards(
    SharedPreferences prefs,
    List<AACCard> cards,
  ) async {
    try {
      await prefs.setString(
        _legacyCardsKey,
        jsonEncode(cards.map((card) => card.toJson()).toList()),
      );
    } catch (error) {
      debugPrint('[CardStorage] legacy SharedPreferences sync failed: $error');
    }
  }

  static Future<List<AACCard>> _applyDefaultCatalogMigration(
    List<AACCard> cards,
    List<AACCard> defaultCards,
    SharedPreferences prefs,
    File file,
    File backupFile,
  ) async {
    final seededVersion = prefs.getInt(_seededDefaultVersionKey) ?? 0;
    if (seededVersion >= defaultCatalogVersion) return cards;

    final hasSeeded = prefs.getBool(_hasSeededDefaultsKey) ?? false;
    var changed = false;

    // Only merge missing defaults on fresh installation where hasSeeded is false.
    // For existing installations, never restore a deleted default card automatically.
    if (!hasSeeded) {
      changed = _mergeMissingDefaults(cards, defaultCards);
    }

    await prefs.setInt(_seededDefaultVersionKey, defaultCatalogVersion);
    if (changed) {
      await _writeCardsFile(file, backupFile, cards);
      debugPrint(
        '[CardStorage] merged new default cards for catalog version '
        '$defaultCatalogVersion without overwriting user cards',
      );
    }
    return cards;
  }

  static bool _mergeMissingDefaults(
    List<AACCard> target,
    List<AACCard> defaults,
  ) {
    var changed = false;
    for (final defaultCard in defaults) {
      final existing = _findDirectChild(target, defaultCard.id);
      if (existing == null) {
        target.add(_cloneCard(defaultCard));
        changed = true;
      } else if (defaultCard.subCards.isNotEmpty) {
        changed =
            _mergeMissingDefaults(existing.subCards, defaultCard.subCards) ||
                changed;
      }
    }
    return changed;
  }

  static AACCard? _findDirectChild(List<AACCard> cards, String id) {
    for (final card in cards) {
      if (card.id == id) return card;
    }
    return null;
  }

  static bool _isInsideDirectory(String filePath, String directoryPath) {
    var normalizedFile = filePath.replaceAll('\\', '/');
    var normalizedDirectory = directoryPath.replaceAll('\\', '/');
    if (Platform.isWindows) {
      normalizedFile = normalizedFile.toLowerCase();
      normalizedDirectory = normalizedDirectory.toLowerCase();
    }
    return normalizedFile == normalizedDirectory ||
        normalizedFile.startsWith('$normalizedDirectory/');
  }

  static bool isAssetImagePath(String? path) {
    if (path == null) return false;
    return path.startsWith('assets/');
  }

  static String _extension(String path, {required String fallback}) {
    final normalized = path.replaceAll('\\', '/');
    final fileName = normalized.split('/').last;
    final dot = fileName.lastIndexOf('.');
    if (dot <= 0 || dot == fileName.length - 1) return fallback;
    return fileName.substring(dot);
  }

  static int _repairIdCounter = 0;

  /// Fast O(N) check for duplicate or empty card IDs anywhere in the card tree.
  static bool hasDuplicateOrEmptyIds(List<AACCard> cards) {
    final seen = <String>{};
    bool visit(List<AACCard> list) {
      for (final card in list) {
        final id = card.id.trim();
        if (id.isEmpty || !seen.add(id)) return true;
        if (visit(card.subCards)) return true;
      }
      return false;
    }

    return visit(cards);
  }

  /// Safely repairs duplicate or empty card IDs in-memory while preserving the
  /// canonical card ID (preferring canonical starter parent for starter IDs)
  /// and keeping all cards, categories, images, GIFs, and recordings intact.
  static int repairDuplicateCardIdsInMemory(
    List<AACCard> cards, {
    Map<String, List<String>>? visibleAdditionsByParent,
  }) {
    final allIds = <String>{};
    final occurrences = <String, List<({AACCard card, String parentId})>>{};

    void collect(List<AACCard> list, String parentId) {
      for (final card in list) {
        final id = card.id.trim();
        if (id.isNotEmpty) {
          allIds.add(id);
          occurrences.putIfAbsent(id, () => []).add((card: card, parentId: parentId));
        } else {
          occurrences.putIfAbsent('', () => []).add((card: card, parentId: parentId));
        }
        collect(card.subCards, id.isEmpty ? parentId : id);
      }
    }

    collect(cards, '__root__');

    String nextUniqueId() {
      var candidate =
          'card_${DateTime.now().microsecondsSinceEpoch}_${_repairIdCounter++}';
      while (allIds.contains(candidate) ||
          candidate.startsWith('seed_') ||
          candidate.startsWith('simpleaac.starter.')) {
        candidate =
            'card_${DateTime.now().microsecondsSinceEpoch}_${_repairIdCounter++}';
      }
      allIds.add(candidate);
      return candidate;
    }

    var repaired = 0;
    for (final entry in occurrences.entries) {
      final id = entry.key;
      final list = entry.value;
      if (id.isNotEmpty && list.length <= 1) continue;

      var canonicalIdx = 0;
      if (id.startsWith('simpleaac.starter.v2.')) {
        final parts = id.split('.');
        if (parts.length >= 5) {
          final expectedParent = parts.sublist(0, 4).join('.');
          final matchIdx = list.indexWhere((o) => o.parentId == expectedParent);
          if (matchIdx >= 0) canonicalIdx = matchIdx;
        }
      }

      for (var i = 0; i < list.length; i++) {
        if (id.isNotEmpty && i == canonicalIdx) continue;
        final item = list[i];
        final newId = nextUniqueId();
        item.card.id = newId;
        repaired++;
        if (visibleAdditionsByParent != null) {
          visibleAdditionsByParent
              .putIfAbsent(item.parentId, () => [])
              .add(newId);
        }
      }
    }
    return repaired;
  }

  /// Creates and verifies a local pre-repair safety snapshot, repairs duplicate
  /// card IDs transactionally, updates visibility metadata, and rolls back on failure.
  static Future<int> repairDuplicateCardIdsOnDisk(
    List<AACCard> cards, {
    required SharedPreferences prefs,
    required File cardsFile,
    required File backupFile,
  }) async {
    if (!hasDuplicateOrEmptyIds(cards)) return 0;

    final preRepairSnapshot = File('${cardsFile.path}.pre_repair.bak');
    if (await cardsFile.exists()) {
      await cardsFile.copy(preRepairSnapshot.path);
      if (!await preRepairSnapshot.exists() ||
          await preRepairSnapshot.length() <= 0) {
        debugPrint(
          '[CardStorage] aborting duplicate-ID repair: safety snapshot failed verification',
        );
        return 0;
      }
    }

    final cloned = cards.map(_cloneCard).toList();
    final Map<String, List<String>> additionsByParent = {};
    final repairedCount = repairDuplicateCardIdsInMemory(
      cloned,
      visibleAdditionsByParent: additionsByParent,
    );
    if (repairedCount == 0) return 0;

    try {
      await _writeCardsFile(cardsFile, backupFile, cloned);

      final rawVis = prefs.getString('visibleCardIdsByParent');
      if (rawVis != null && rawVis.isNotEmpty && additionsByParent.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawVis);
          if (decoded is Map<String, dynamic>) {
            var visChanged = false;
            for (final addEntry in additionsByParent.entries) {
              final existing = decoded[addEntry.key];
              if (existing is List) {
                final set = existing.map((e) => e.toString()).toSet();
                set.addAll(addEntry.value);
                decoded[addEntry.key] = set.toList();
                visChanged = true;
              }
            }
            if (visChanged) {
              await prefs.setString('visibleCardIdsByParent', jsonEncode(decoded));
            }
          }
        } catch (_) {}
      }

      cards
        ..clear()
        ..addAll(cloned);
      await _syncLegacyCards(prefs, cards);
      debugPrint(
        '[CardStorage] safely repaired $repairedCount duplicate/empty card ID(s) with verified pre-repair snapshot',
      );
      return repairedCount;
    } catch (e) {
      debugPrint('[CardStorage] duplicate-ID repair failed, rolling back: $e');
      if (await preRepairSnapshot.exists()) {
        try {
          await preRepairSnapshot.copy(cardsFile.path);
        } catch (_) {}
      }
      return 0;
    }
  }

  static String _safeFileComponent(String value) {
    return value.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }
}
