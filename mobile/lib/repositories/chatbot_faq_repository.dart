import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mobile/data/default_chatbot_faqs.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/services/chatbot/offline_chat_engine.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite/sqflite.dart';

class FaqEntryWithVariants {
  final int id;
  final String slug;
  final String category;
  final String canonicalQuestion;
  final String? keywords;
  final String answer;
  final List<String> variants;
  final List<String> normalizedVariants;

  const FaqEntryWithVariants({
    required this.id,
    required this.slug,
    required this.category,
    required this.canonicalQuestion,
    required this.keywords,
    required this.answer,
    required this.variants,
    required this.normalizedVariants,
  });
}

class ChatbotFaqRepository {
  ChatbotFaqRepository._();

  static final ChatbotFaqRepository instance = ChatbotFaqRepository._();

  static const String bundleStateKey = 'chatbot_faqs_bundle';
  static const String _legacyCatalogKey = 'chatbot_faqs';
  static const String defaultFallbackAppVersion = '1.0.0+1';

  List<FaqEntryWithVariants>? _memoryCache;
  Future<void>? _ensureInFlight;
  Database? _verifiedDb;
  String? _verifiedAppVersion;

  Future<String> Function()? _appVersionResolver;
  List<Map<String, Object?>>? _bundledFaqsOverride;

  @visibleForTesting
  set appVersionResolver(Future<String> Function()? resolver) {
    _appVersionResolver = resolver;
    invalidateMemoryCache();
  }

  @visibleForTesting
  set bundledFaqsOverride(List<Map<String, Object?>>? items) {
    _bundledFaqsOverride = items;
    invalidateMemoryCache();
  }

  void invalidateMemoryCache() {
    _memoryCache = null;
    _verifiedDb = null;
    _verifiedAppVersion = null;
  }

  @visibleForTesting
  void resetForTesting() {
    _appVersionResolver = null;
    _bundledFaqsOverride = null;
    invalidateMemoryCache();
  }

  /// Memastikan FAQ bundel rilis sudah terimpor di SQLite lokal, dan mengimpor
  /// ulang (menimpa data lama) ketika versi aplikasi terdeteksi lebih baru.
  Future<void> ensureSeeded() {
    return _ensureInFlight ??= _doEnsureBundledFaqs().whenComplete(() {
      _ensureInFlight = null;
    });
  }

  Future<void> _doEnsureBundledFaqs() async {
    final db = await LocalDatabase.instance.database;
    final currentVersion = await _resolveCurrentAppVersion();

    if (identical(_verifiedDb, db) && _verifiedAppVersion == currentVersion) {
      return;
    }

    final stateRows = await db.query(
      'catalog_sync_state',
      columns: const ['server_version'],
      where: 'catalog_key = ?',
      whereArgs: const [bundleStateKey],
      limit: 1,
    );
    final storedVersion = stateRows.isEmpty
        ? null
        : stateRows.first['server_version']?.toString().trim();

    final totalCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM chatbot_faqs'),
        ) ??
        0;

    final needsInitialImport =
        totalCount == 0 || storedVersion == null || storedVersion.isEmpty;
    final needsUpgradeOverwrite = !needsInitialImport &&
        isNewerAppVersion(currentVersion, storedVersion);

    if (needsInitialImport || needsUpgradeOverwrite) {
      final bundledItems = _bundledFaqsOverride ?? defaultChatbotFaqs;
      final nowIso = DateTime.now().toIso8601String();

      await db.transaction((txn) async {
        await txn.delete('chatbot_faq_variants');
        await txn.delete('chatbot_faqs');
        await txn.delete(
          'catalog_sync_state',
          where: 'catalog_key = ?',
          whereArgs: const [_legacyCatalogKey],
        );

        await _insertBundledFaqItemsInTxn(txn, bundledItems);

        await txn.insert(
          'catalog_sync_state',
          {
            'catalog_key': bundleStateKey,
            'initial_sync_completed': 1,
            'last_completed_page': 1,
            'server_version': currentVersion,
            'max_updated_at': nowIso,
            'last_checked_at': nowIso,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });

      _memoryCache = null;
    }

    _verifiedDb = db;
    _verifiedAppVersion = currentVersion;
  }

  Future<String> _resolveCurrentAppVersion() async {
    if (_appVersionResolver != null) {
      final resolved = (await _appVersionResolver!()).trim();
      if (resolved.isNotEmpty) return resolved;
    }

    try {
      final info = await PackageInfo.fromPlatform();
      final ver = info.version.trim();
      final build = info.buildNumber.trim();
      if (ver.isNotEmpty) {
        return build.isNotEmpty ? '$ver+$build' : ver;
      }
    } catch (_) {
      // Lingkungan pengujian tanpa platform channel memakai konstanta build atau versi bawaan.
    }

    const envName = String.fromEnvironment('FLUTTER_BUILD_NAME');
    const envBuild = String.fromEnvironment('FLUTTER_BUILD_NUMBER');
    if (envName.isNotEmpty) {
      return envBuild.isNotEmpty ? '$envName+$envBuild' : envName;
    }

    return defaultFallbackAppVersion;
  }

  /// Membandingkan dua string versi rilis Flutter (`major.minor.patch+build`).
  @visibleForTesting
  static bool isNewerAppVersion(String current, String previous) {
    final curr = current.trim();
    final prev = previous.trim();
    if (curr.isEmpty || curr == prev) return false;
    if (prev.isEmpty) return true;

    final parsedCurr = _ParsedAppVersion.tryParse(curr);
    final parsedPrev = _ParsedAppVersion.tryParse(prev);
    if (parsedCurr == null || parsedPrev == null) {
      return curr != prev;
    }
    return parsedCurr.compareTo(parsedPrev) > 0;
  }

  Future<List<FaqEntryWithVariants>> getActiveFaqsWithVariants() async {
    await ensureSeeded();
    if (_memoryCache != null) return _memoryCache!;

    final db = await LocalDatabase.instance.database;

    final faqRows = await db.query(
      'chatbot_faqs',
      where: 'is_active = 1',
      orderBy: 'id ASC',
    );
    if (faqRows.isEmpty) {
      _memoryCache = const [];
      return const [];
    }

    final variantRows = await db.query(
      'chatbot_faq_variants',
      orderBy: 'id ASC',
    );
    final variantsByFaqId = <int, List<Map<String, Object?>>>{};
    for (final v in variantRows) {
      final faqId = (v['faq_id'] as num).toInt();
      (variantsByFaqId[faqId] ??= []).add(v);
    }

    final built = <FaqEntryWithVariants>[];
    for (final row in faqRows) {
      final id = (row['id'] as num).toInt();
      final canonical = row['canonical_question']?.toString() ?? '';
      final rawVariants = variantsByFaqId[id] ?? const [];

      final variants = rawVariants.isEmpty
          ? <String>[canonical]
          : rawVariants
              .map((r) => r['question_text']?.toString() ?? '')
              .where((s) => s.isNotEmpty)
              .toList(growable: false);
      final normalized = rawVariants.isEmpty
          ? <String>[OfflineChatEngine.normalizeText(canonical)]
          : rawVariants
              .map((r) => r['normalized_text']?.toString() ?? '')
              .where((s) => s.isNotEmpty)
              .toList(growable: false);

      built.add(
        FaqEntryWithVariants(
          id: id,
          slug: row['slug']?.toString() ?? 'faq-$id',
          category: row['category']?.toString() ?? 'umum',
          canonicalQuestion: canonical,
          keywords: row['keywords']?.toString(),
          answer: row['answer']?.toString() ?? '',
          variants: variants,
          normalizedVariants: normalized,
        ),
      );
    }

    _memoryCache = built;
    return built;
  }

  static Future<void> _insertBundledFaqItemsInTxn(
    Transaction txn,
    List<Map<String, Object?>> items,
  ) async {
    for (final raw in items) {
      final id = int.tryParse(raw['id']?.toString() ?? '');
      final slug = raw['slug']?.toString().trim() ?? '';
      if (id == null || slug.isEmpty) continue;

      final canonical = (raw['canonical_question'] ?? '').toString().trim();
      final answer = (raw['answer'] ?? '').toString().trim();
      final category = (raw['category'] ?? 'umum').toString().trim();
      final keywords = raw['keywords']?.toString();
      final isActive = raw['is_active'] == null
          ? true
          : (raw['is_active'] == true ||
              raw['is_active'] == 1 ||
              raw['is_active']?.toString() == '1');
      final updatedAt = raw['updated_at']?.toString();

      await txn.insert(
        'chatbot_faqs',
        {
          'id': id,
          'slug': slug,
          'category': category,
          'canonical_question': canonical,
          'keywords': keywords,
          'answer': answer,
          'is_active': isActive ? 1 : 0,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (!isActive) continue;

      final rawVariants = raw['question_variants'];
      final variantStrings = <String>{
        if (canonical.isNotEmpty) canonical,
        if (rawVariants is List)
          ...rawVariants
              .map((e) => e?.toString().trim() ?? '')
              .where((s) => s.isNotEmpty),
      };

      for (final variant in variantStrings) {
        await txn.insert('chatbot_faq_variants', {
          'faq_id': id,
          'question_text': variant,
          'normalized_text': OfflineChatEngine.normalizeText(variant),
        });
      }
    }
  }
}

class _ParsedAppVersion implements Comparable<_ParsedAppVersion> {
  final List<int> segments;
  final String? preRelease;
  final int buildNumber;
  final String rawBuild;

  const _ParsedAppVersion({
    required this.segments,
    required this.preRelease,
    required this.buildNumber,
    required this.rawBuild,
  });

  static _ParsedAppVersion? tryParse(String raw) {
    final plusIdx = raw.indexOf('+');
    final versionAndPre = plusIdx >= 0 ? raw.substring(0, plusIdx) : raw;
    final rawBuild = plusIdx >= 0 ? raw.substring(plusIdx + 1).trim() : '';

    final dashIdx = versionAndPre.indexOf('-');
    final coreStr =
        dashIdx >= 0 ? versionAndPre.substring(0, dashIdx) : versionAndPre;
    final preRelease = dashIdx >= 0
        ? versionAndPre.substring(dashIdx + 1).trim()
        : null;

    if (coreStr.isEmpty) return null;
    final parts = coreStr.split('.');
    final segments = <int>[];
    for (final p in parts) {
      final parsed = int.tryParse(p.trim());
      if (parsed == null) return null;
      segments.add(parsed);
    }

    final buildNumber =
        rawBuild.isEmpty ? 0 : (int.tryParse(rawBuild) ?? -1);

    return _ParsedAppVersion(
      segments: segments,
      preRelease: (preRelease != null && preRelease.isEmpty) ? null : preRelease,
      buildNumber: buildNumber,
      rawBuild: rawBuild,
    );
  }

  @override
  int compareTo(_ParsedAppVersion other) {
    final maxLen = math.max(segments.length, other.segments.length);
    for (int i = 0; i < maxLen; i++) {
      final a = i < segments.length ? segments[i] : 0;
      final b = i < other.segments.length ? other.segments[i] : 0;
      if (a != b) return a.compareTo(b);
    }

    if (preRelease != other.preRelease) {
      if (preRelease == null) return 1;
      if (other.preRelease == null) return -1;
      final preCmp = preRelease!.compareTo(other.preRelease!);
      if (preCmp != 0) return preCmp;
    }

    if (buildNumber >= 0 && other.buildNumber >= 0) {
      return buildNumber.compareTo(other.buildNumber);
    }
    return rawBuild.compareTo(other.rawBuild);
  }
}
