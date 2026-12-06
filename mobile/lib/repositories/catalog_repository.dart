import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/food.dart';
import 'package:mobile/models/supplement.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:sqflite/sqflite.dart';

class CatalogStateSnapshot {
  final bool foodsReady;
  final bool supplementsReady;
  final bool isInitialDownloading;
  final String? errorMessage;
  final int dataRevision;

  const CatalogStateSnapshot({
    this.foodsReady = false,
    this.supplementsReady = false,
    this.isInitialDownloading = false,
    this.errorMessage,
    this.dataRevision = 0,
  });

  CatalogStateSnapshot copyWith({
    bool? foodsReady,
    bool? supplementsReady,
    bool? isInitialDownloading,
    String? errorMessage,
    bool clearError = false,
    int? dataRevision,
  }) {
    return CatalogStateSnapshot(
      foodsReady: foodsReady ?? this.foodsReady,
      supplementsReady: supplementsReady ?? this.supplementsReady,
      isInitialDownloading: isInitialDownloading ?? this.isInitialDownloading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      dataRevision: dataRevision ?? this.dataRevision,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CatalogStateSnapshot &&
        other.foodsReady == foodsReady &&
        other.supplementsReady == supplementsReady &&
        other.isInitialDownloading == isInitialDownloading &&
        other.errorMessage == errorMessage &&
        other.dataRevision == dataRevision;
  }

  @override
  int get hashCode => Object.hash(
        foodsReady,
        supplementsReady,
        isInitialDownloading,
        errorMessage,
        dataRevision,
      );
}

class CatalogRepository {
  CatalogRepository._();

  static final CatalogRepository instance = CatalogRepository._();

  static const String _foodsKey = 'foods';
  static const String _supplementsKey = 'supplements';
  static const int _pageSize = 100;
  static const int defaultBrowseBatchSize = 80;
  static const Duration _httpTimeout = Duration(seconds: 15);

  final ValueNotifier<CatalogStateSnapshot> stateNotifier =
      ValueNotifier<CatalogStateSnapshot>(const CatalogStateSnapshot());

  http.Client _httpClient = http.Client();
  Future<void>? _syncInFlight;

  Database? _cachedDb;
  List<Food>? _cachedInitialFoods;
  List<Supplement>? _cachedInitialSupplements;
  int _dataRevision = 0;

  @visibleForTesting
  set httpClient(http.Client client) => _httpClient = client;

  void _ensureCacheDbMatches(Database db) {
    if (!identical(_cachedDb, db)) {
      _cachedDb = db;
      _cachedInitialFoods = null;
      _cachedInitialSupplements = null;
    }
  }

  void _invalidateMemoryCache({bool foodChanged = true, bool suppChanged = true}) {
    if (foodChanged) _cachedInitialFoods = null;
    if (suppChanged) _cachedInitialSupplements = null;
    _dataRevision++;
  }

  List<Food>? peekInitialFoodsSync() {
    final openDb = LocalDatabase.instance.currentOpenDatabase;
    if (openDb == null || !identical(_cachedDb, openDb)) return null;
    return _cachedInitialFoods;
  }

  List<Supplement>? peekInitialSupplementsSync() {
    final openDb = LocalDatabase.instance.currentOpenDatabase;
    if (openDb == null || !identical(_cachedDb, openDb)) return null;
    return _cachedInitialSupplements;
  }

  Future<void> warmUpMemoryCache() async {
    try {
      if (peekInitialFoodsSync() == null && await isFoodCatalogAvailable()) {
        await getAllFoods(limit: defaultBrowseBatchSize);
      }
      if (peekInitialSupplementsSync() == null &&
          await isSupplementCatalogAvailable()) {
        await getAllSupplements(limit: defaultBrowseBatchSize);
      }
    } catch (_) {
      // Non-fatal background warm-up.
    }
  }

  Future<bool> isFoodCatalogAvailable() async {
    final db = await LocalDatabase.instance.database;
    final state = await _getCatalogState(db, _foodsKey);
    if ((state?['initial_sync_completed'] as num?)?.toInt() == 1) {
      return true;
    }
    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM food_catalog'),
        ) ??
        0;
    return count > 0;
  }

  Future<bool> isSupplementCatalogAvailable() async {
    final db = await LocalDatabase.instance.database;
    final state = await _getCatalogState(db, _supplementsKey);
    if ((state?['initial_sync_completed'] as num?)?.toInt() == 1) {
      return true;
    }
    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM supplement_catalog'),
        ) ??
        0;
    return count > 0;
  }

  Future<List<Food>> getAllFoods({
    String? category,
    int? limit,
    int offset = 0,
  }) async {
    final db = await LocalDatabase.instance.database;
    _ensureCacheDbMatches(db);
    final hasCategory = category != null && category.trim().isNotEmpty;

    if (!hasCategory &&
        offset == 0 &&
        limit == defaultBrowseBatchSize &&
        _cachedInitialFoods != null) {
      return _cachedInitialFoods!;
    }

    final args = <Object?>[
      if (hasCategory) category.trim(),
      if (limit != null) ...[limit, offset],
    ];

    final rows = await db.rawQuery(
      '''
      SELECT id, name, category, calories, protein, carbohydrate, fat
      FROM food_catalog
      ${hasCategory ? 'WHERE category = ?' : ''}
      ORDER BY name_lower ASC
      ${limit != null ? 'LIMIT ? OFFSET ?' : ''}
      ''',
      args,
    );

    final mapped = rows.map(Food.fromCatalogRow).toList(growable: false);
    if (!hasCategory && offset == 0) {
      if (limit == defaultBrowseBatchSize) {
        _cachedInitialFoods = mapped;
      } else if (limit == null && _cachedInitialFoods == null) {
        _cachedInitialFoods = mapped.length <= defaultBrowseBatchSize
            ? mapped
            : mapped.sublist(0, defaultBrowseBatchSize);
      }
    }
    return mapped;
  }

  Future<List<Supplement>> getAllSupplements({
    int? limit,
    int offset = 0,
  }) async {
    final db = await LocalDatabase.instance.database;
    _ensureCacheDbMatches(db);

    if (offset == 0 &&
        limit == defaultBrowseBatchSize &&
        _cachedInitialSupplements != null) {
      return _cachedInitialSupplements!;
    }

    final args = <Object?>[
      if (limit != null) ...[limit, offset],
    ];

    final rows = await db.rawQuery(
      '''
      SELECT id, name, composition, dosage_form, packaging, usage_rule, source, image_url
      FROM supplement_catalog
      ORDER BY name_lower ASC
      ${limit != null ? 'LIMIT ? OFFSET ?' : ''}
      ''',
      args,
    );

    final mapped = rows
        .map((r) => Supplement.fromCatalogRow(r, baseUrl: ApiConfig.baseUrl))
        .toList(growable: false);
    if (offset == 0) {
      if (limit == defaultBrowseBatchSize) {
        _cachedInitialSupplements = mapped;
      } else if (limit == null && _cachedInitialSupplements == null) {
        _cachedInitialSupplements = mapped.length <= defaultBrowseBatchSize
            ? mapped
            : mapped.sublist(0, defaultBrowseBatchSize);
      }
    }
    return mapped;
  }

  Future<List<Food>> searchFoods(
    String query, {
    String? category,
    int? limit,
    int offset = 0,
  }) async {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return getAllFoods(category: category, limit: limit, offset: offset);
    }

    final db = await LocalDatabase.instance.database;
    _ensureCacheDbMatches(db);
    final escaped = _escapeLike(trimmed);
    final whereParts = <String>["name_lower LIKE ? ESCAPE '\\'"];
    final args = <Object?>['%$escaped%'];

    if (category != null && category.trim().isNotEmpty) {
      whereParts.add('category = ?');
      args.add(category.trim());
    }

    final queryArgs = <Object?>[
      ...args,
      '$escaped%',
      if (limit != null) ...[limit, offset],
    ];

    // Rank prefix matches ahead of substring matches using name_lower index.
    final rows = await db.rawQuery(
      '''
      SELECT id, name, category, calories, protein, carbohydrate, fat
      FROM food_catalog
      WHERE ${whereParts.join(' AND ')}
      ORDER BY CASE WHEN name_lower LIKE ? ESCAPE '\\' THEN 0 ELSE 1 END, name_lower ASC
      ${limit != null ? 'LIMIT ? OFFSET ?' : ''}
      ''',
      queryArgs,
    );

    return rows.map(Food.fromCatalogRow).toList(growable: false);
  }

  Future<List<Supplement>> searchSupplements(
    String query, {
    int? limit,
    int offset = 0,
  }) async {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return getAllSupplements(limit: limit, offset: offset);
    }

    final db = await LocalDatabase.instance.database;
    _ensureCacheDbMatches(db);
    final escaped = _escapeLike(trimmed);
    final queryArgs = <Object?>[
      '%$escaped%',
      '$escaped%',
      if (limit != null) ...[limit, offset],
    ];

    final rows = await db.rawQuery(
      '''
      SELECT id, name, composition, dosage_form, packaging, usage_rule, source, image_url
      FROM supplement_catalog
      WHERE name_lower LIKE ? ESCAPE '\\'
      ORDER BY CASE WHEN name_lower LIKE ? ESCAPE '\\' THEN 0 ELSE 1 END, name_lower ASC
      ${limit != null ? 'LIMIT ? OFFSET ?' : ''}
      ''',
      queryArgs,
    );

    return rows
        .map((r) => Supplement.fromCatalogRow(r, baseUrl: ApiConfig.baseUrl))
        .toList(growable: false);
  }

  Future<void> syncCatalogs() {
    return _syncInFlight ??= _doSyncCatalogs().whenComplete(() {
      _syncInFlight = null;
    });
  }

  Future<void> _doSyncCatalogs() async {
    final db = await LocalDatabase.instance.database;
    _ensureCacheDbMatches(db);
    final foodsState = await _getCatalogState(db, _foodsKey);
    final suppState = await _getCatalogState(db, _supplementsKey);

    final foodsCompleted =
        (foodsState?['initial_sync_completed'] as num?)?.toInt() == 1;
    final suppCompleted =
        (suppState?['initial_sync_completed'] as num?)?.toInt() == 1;
    final foodsHasRows = foodsCompleted ||
        (Sqflite.firstIntValue(
                  await db.rawQuery('SELECT COUNT(*) FROM food_catalog'),
                ) ??
                0) >
            0;
    final suppHasRows = suppCompleted ||
        (Sqflite.firstIntValue(
                  await db.rawQuery('SELECT COUNT(*) FROM supplement_catalog'),
                ) ??
                0) >
            0;

    stateNotifier.value = CatalogStateSnapshot(
      foodsReady: foodsHasRows,
      supplementsReady: suppHasRows,
      isInitialDownloading: !foodsCompleted || !suppCompleted,
      dataRevision: _dataRevision,
    );

    try {
      if (!foodsCompleted) {
        await _downloadInitialFoods(db, foodsState);
      }
      if (!suppCompleted) {
        await _downloadInitialSupplements(db, suppState);
      }

      if (foodsCompleted && suppCompleted) {
        await _checkAndApplyIncrementalUpdate(db, foodsState!, suppState!);
      }

      ConnectivityService.instance.reportSuccess();
      stateNotifier.value = CatalogStateSnapshot(
        foodsReady: await isFoodCatalogAvailable(),
        supplementsReady: await isSupplementCatalogAvailable(),
        isInitialDownloading: false,
        dataRevision: _dataRevision,
      );
    } catch (e) {
      if (ConnectivityService.isNetworkOrServerError(e)) {
        unawaited(ConnectivityService.instance.reportFailure());
      }
      final nowFoodsReady = await isFoodCatalogAvailable();
      final nowSuppReady = await isSupplementCatalogAvailable();
      stateNotifier.value = CatalogStateSnapshot(
        foodsReady: nowFoodsReady,
        supplementsReady: nowSuppReady,
        isInitialDownloading: false,
        dataRevision: _dataRevision,
        errorMessage: (!nowFoodsReady || !nowSuppReady)
            ? 'Katalog belum tersedia secara lokal. Hubungkan perangkat ke internet untuk mengunduh katalog pertama kali.'
            : null,
      );
    }
  }

  Future<void> _downloadInitialFoods(
    Database db,
    Map<String, Object?>? existingState,
  ) async {
    int lastCompletedPage =
        (existingState?['last_completed_page'] as num?)?.toInt() ?? 0;
    int nextPage = lastCompletedPage + 1;
    int lastPage = nextPage;
    String? catalogVersion;
    String? maxUpdatedAt;

    while (nextPage <= lastPage) {
      final uri = Uri.parse('${ApiConfig.apiBaseUrl}/foods').replace(
        queryParameters: {
          'per_page': '$_pageSize',
          'order_by': 'id',
          'page': '$nextPage',
        },
      );

      final response = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_httpTimeout);

      if (response.statusCode != 200) {
        throw Exception('Gagal mengunduh katalog makanan (HTTP ${response.statusCode}).');
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (decoded['data'] as List<dynamic>?) ?? const <dynamic>[];
      final meta = (decoded['meta'] as Map<String, dynamic>?) ?? const {};
      lastPage = (meta['last_page'] as num?)?.toInt() ?? 1;
      catalogVersion = meta['catalog_version']?.toString() ?? catalogVersion;
      maxUpdatedAt = meta['max_updated_at']?.toString() ?? maxUpdatedAt;

      final isFinalPage = nextPage >= lastPage;

      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final raw in items) {
          if (raw is! Map<String, dynamic>) continue;
          batch.insert(
            'food_catalog',
            _mapFoodApiToCatalogRow(raw),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          final itemUpdated = raw['updated_at']?.toString();
          if (itemUpdated != null &&
              itemUpdated.isNotEmpty &&
              (maxUpdatedAt == null || itemUpdated.compareTo(maxUpdatedAt!) > 0)) {
            maxUpdatedAt = itemUpdated;
          }
        }

        batch.insert(
          'catalog_sync_state',
          {
            'catalog_key': _foodsKey,
            'initial_sync_completed': isFinalPage ? 1 : 0,
            'last_completed_page': nextPage,
            'server_version': isFinalPage ? catalogVersion : null,
            'max_updated_at': maxUpdatedAt,
            'last_checked_at': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await batch.commit(noResult: true);
      });

      if (items.isNotEmpty) {
        _invalidateMemoryCache(foodChanged: true, suppChanged: false);
        if (nextPage == 1 || isFinalPage) {
          stateNotifier.value = stateNotifier.value.copyWith(
            foodsReady: true,
            dataRevision: _dataRevision,
          );
        }
      }

      nextPage++;
    }
  }

  Future<void> _downloadInitialSupplements(
    Database db,
    Map<String, Object?>? existingState,
  ) async {
    int lastCompletedPage =
        (existingState?['last_completed_page'] as num?)?.toInt() ?? 0;
    int nextPage = lastCompletedPage + 1;
    int lastPage = nextPage;
    String? catalogVersion;
    String? maxUpdatedAt;

    while (nextPage <= lastPage) {
      final uri = Uri.parse('${ApiConfig.apiBaseUrl}/supplements').replace(
        queryParameters: {
          'per_page': '$_pageSize',
          'order_by': 'id',
          'page': '$nextPage',
        },
      );

      final response = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_httpTimeout);

      if (response.statusCode != 200) {
        throw Exception('Gagal mengunduh katalog suplemen (HTTP ${response.statusCode}).');
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (decoded['data'] as List<dynamic>?) ?? const <dynamic>[];
      final meta = (decoded['meta'] as Map<String, dynamic>?) ?? const {};
      lastPage = (meta['last_page'] as num?)?.toInt() ?? 1;
      catalogVersion = meta['catalog_version']?.toString() ?? catalogVersion;
      maxUpdatedAt = meta['max_updated_at']?.toString() ?? maxUpdatedAt;

      final isFinalPage = nextPage >= lastPage;

      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final raw in items) {
          if (raw is! Map<String, dynamic>) continue;
          batch.insert(
            'supplement_catalog',
            _mapSupplementApiToCatalogRow(raw),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          final itemUpdated = raw['updated_at']?.toString();
          if (itemUpdated != null &&
              itemUpdated.isNotEmpty &&
              (maxUpdatedAt == null || itemUpdated.compareTo(maxUpdatedAt!) > 0)) {
            maxUpdatedAt = itemUpdated;
          }
        }

        batch.insert(
          'catalog_sync_state',
          {
            'catalog_key': _supplementsKey,
            'initial_sync_completed': isFinalPage ? 1 : 0,
            'last_completed_page': nextPage,
            'server_version': isFinalPage ? catalogVersion : null,
            'max_updated_at': maxUpdatedAt,
            'last_checked_at': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await batch.commit(noResult: true);
      });

      if (items.isNotEmpty) {
        _invalidateMemoryCache(foodChanged: false, suppChanged: true);
        if (nextPage == 1 || isFinalPage) {
          stateNotifier.value = stateNotifier.value.copyWith(
            supplementsReady: true,
            dataRevision: _dataRevision,
          );
        }
      }

      nextPage++;
    }
  }

  Future<void> _checkAndApplyIncrementalUpdate(
    Database db,
    Map<String, Object?> foodsState,
    Map<String, Object?> suppState,
  ) async {
    final versionUri = Uri.parse('${ApiConfig.apiBaseUrl}/catalog/version');
    final versionRes = await _httpClient
        .get(versionUri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (versionRes.statusCode == 404) {
      // Fallback if backend has not yet deployed /catalog/version: compare total & max_updated_at via lightweight 1-row check.
      await _fallbackCheckSingleCatalog(
        db: db,
        endpoint: 'foods',
        catalogKey: _foodsKey,
        localState: foodsState,
      );
      await _fallbackCheckSingleCatalog(
        db: db,
        endpoint: 'supplements',
        catalogKey: _supplementsKey,
        localState: suppState,
      );
      return;
    }

    if (versionRes.statusCode != 200) return;

    final decoded = jsonDecode(versionRes.body) as Map<String, dynamic>;
    final data = (decoded['data'] as Map<String, dynamic>?) ?? const {};

    final remoteFoods = (data['foods'] as Map<String, dynamic>?) ?? const {};
    final remoteSupp =
        (data['supplements'] as Map<String, dynamic>?) ?? const {};

    final localFoodVer = foodsState['server_version']?.toString();
    final remoteFoodVer = remoteFoods['version']?.toString();
    if (remoteFoodVer != null && remoteFoodVer != localFoodVer) {
      await _syncIncrementalCatalog(
        db: db,
        endpoint: 'foods',
        tableName: 'food_catalog',
        catalogKey: _foodsKey,
        localState: foodsState,
        remoteVersion: remoteFoodVer,
        remoteCount: (remoteFoods['count'] as num?)?.toInt(),
        remoteMaxUpdatedAt: remoteFoods['max_updated_at']?.toString(),
        mapper: _mapFoodApiToCatalogRow,
      );
    } else {
      await _touchLastChecked(db, _foodsKey);
    }

    final localSuppVer = suppState['server_version']?.toString();
    final remoteSuppVer = remoteSupp['version']?.toString();
    if (remoteSuppVer != null && remoteSuppVer != localSuppVer) {
      await _syncIncrementalCatalog(
        db: db,
        endpoint: 'supplements',
        tableName: 'supplement_catalog',
        catalogKey: _supplementsKey,
        localState: suppState,
        remoteVersion: remoteSuppVer,
        remoteCount: (remoteSupp['count'] as num?)?.toInt(),
        remoteMaxUpdatedAt: remoteSupp['max_updated_at']?.toString(),
        mapper: _mapSupplementApiToCatalogRow,
      );
    } else {
      await _touchLastChecked(db, _supplementsKey);
    }
  }

  Future<void> _fallbackCheckSingleCatalog({
    required Database db,
    required String endpoint,
    required String catalogKey,
    required Map<String, Object?> localState,
  }) async {
    final uri = Uri.parse('${ApiConfig.apiBaseUrl}/$endpoint').replace(
      queryParameters: {'per_page': '1', 'page': '1'},
    );
    final res = await _httpClient
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return;

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final meta = (decoded['meta'] as Map<String, dynamic>?) ?? const {};
    final remoteTotal = (meta['total'] as num?)?.toInt() ?? 0;
    final remoteVer =
        meta['catalog_version']?.toString() ?? 'total:$remoteTotal';
    final localVer = localState['server_version']?.toString();

    if (remoteVer != localVer) {
      await _syncIncrementalCatalog(
        db: db,
        endpoint: endpoint,
        tableName:
            catalogKey == _foodsKey ? 'food_catalog' : 'supplement_catalog',
        catalogKey: catalogKey,
        localState: localState,
        remoteVersion: remoteVer,
        remoteCount: remoteTotal,
        remoteMaxUpdatedAt: meta['max_updated_at']?.toString(),
        mapper: catalogKey == _foodsKey
            ? _mapFoodApiToCatalogRow
            : _mapSupplementApiToCatalogRow,
      );
    }
  }

  Future<void> _syncIncrementalCatalog({
    required Database db,
    required String endpoint,
    required String tableName,
    required String catalogKey,
    required Map<String, Object?> localState,
    required String remoteVersion,
    required int? remoteCount,
    required String? remoteMaxUpdatedAt,
    required Map<String, Object?> Function(Map<String, dynamic>) mapper,
  }) async {
    final updatedSince = localState['max_updated_at']?.toString();
    int page = 1;
    int lastPage = 1;
    String? latestUpdated = remoteMaxUpdatedAt ?? updatedSince;

    while (page <= lastPage) {
      final params = <String, String>{
        'per_page': '$_pageSize',
        'order_by': 'id',
        'page': '$page',
        if (updatedSince != null && updatedSince.isNotEmpty)
          'updated_since': updatedSince,
      };
      final uri = Uri.parse('${ApiConfig.apiBaseUrl}/$endpoint')
          .replace(queryParameters: params);

      final res = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_httpTimeout);
      if (res.statusCode != 200) {
        throw Exception('Gagal memperbarui katalog $catalogKey.');
      }

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final items = (decoded['data'] as List<dynamic>?) ?? const <dynamic>[];
      final meta = (decoded['meta'] as Map<String, dynamic>?) ?? const {};
      lastPage = (meta['last_page'] as num?)?.toInt() ?? 1;

      if (items.isNotEmpty) {
        await db.transaction((txn) async {
          final batch = txn.batch();
          for (final raw in items) {
            if (raw is! Map<String, dynamic>) continue;
            batch.insert(
              tableName,
              mapper(raw),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            final itemUpdated = raw['updated_at']?.toString();
            if (itemUpdated != null &&
                itemUpdated.isNotEmpty &&
                (latestUpdated == null ||
                    itemUpdated.compareTo(latestUpdated!) > 0)) {
              latestUpdated = itemUpdated;
            }
          }
          await batch.commit(noResult: true);
        });
        _invalidateMemoryCache(
          foodChanged: catalogKey == _foodsKey,
          suppChanged: catalogKey == _supplementsKey,
        );
      }

      page++;
    }

    // If local count differs from remoteCount (e.g. item created without updated_at change or deleted), reconcile safely without emptying table.
    if (remoteCount != null) {
      final localCount = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM $tableName'),
          ) ??
          0;
      if (localCount < remoteCount && updatedSince != null) {
        // Items existed with null/older updated_at: run full non-destructive upsert without clearing local rows.
        await _syncIncrementalCatalog(
          db: db,
          endpoint: endpoint,
          tableName: tableName,
          catalogKey: catalogKey,
          localState: {...localState, 'max_updated_at': null},
          remoteVersion: remoteVersion,
          remoteCount: null,
          remoteMaxUpdatedAt: latestUpdated,
          mapper: mapper,
        );
        return;
      } else if (localCount > remoteCount && remoteCount > 0) {
        await _pruneRemovedCatalogIds(
          db: db,
          catalogKey: catalogKey,
          tableName: tableName,
          expectedCount: remoteCount,
        );
      }
    }

    await db.update(
      'catalog_sync_state',
      {
        'initial_sync_completed': 1,
        'server_version': remoteVersion,
        'max_updated_at': latestUpdated,
        'last_checked_at': DateTime.now().toIso8601String(),
      },
      where: 'catalog_key = ?',
      whereArgs: [catalogKey],
    );
  }

  Future<void> _pruneRemovedCatalogIds({
    required Database db,
    required String catalogKey,
    required String tableName,
    required int expectedCount,
  }) async {
    try {
      final uri =
          Uri.parse('${ApiConfig.apiBaseUrl}/catalog/version?include_ids=1');
      final res = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return;

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final data = (decoded['data'] as Map<String, dynamic>?) ?? const {};
      final catData = (data[catalogKey] as Map<String, dynamic>?) ?? const {};
      final idsRaw = catData['ids'];
      if (idsRaw is! List || idsRaw.length != expectedCount || idsRaw.isEmpty) {
        return;
      }
      final validIds = idsRaw.map((e) => (e as num).toInt()).toList();
      final placeholders = List.filled(validIds.length, '?').join(',');
      await db.delete(
        tableName,
        where: 'id NOT IN ($placeholders)',
        whereArgs: validIds,
      );
      _invalidateMemoryCache(
        foodChanged: catalogKey == _foodsKey,
        suppChanged: catalogKey == _supplementsKey,
      );
    } catch (_) {
      // Non-fatal: keep existing local items intact if pruning check fails.
    }
  }

  Future<Map<String, Object?>?> _getCatalogState(
    Database db,
    String key,
  ) async {
    final rows = await db.query(
      'catalog_sync_state',
      where: 'catalog_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> _touchLastChecked(Database db, String key) async {
    await db.update(
      'catalog_sync_state',
      {'last_checked_at': DateTime.now().toIso8601String()},
      where: 'catalog_key = ?',
      whereArgs: [key],
    );
  }

  static Map<String, Object?> _mapFoodApiToCatalogRow(
    Map<String, dynamic> json,
  ) {
    final name = (json['nama_makanan'] ?? json['name'] ?? '').toString().trim();
    return {
      'id': int.parse(json['id'].toString()),
      'name': name,
      'name_lower': name.toLowerCase(),
      'category': json['kategori']?.toString() ?? json['category']?.toString(),
      'calories':
          double.tryParse((json['kalori_kkal'] ?? json['calories'] ?? 0).toString()) ?? 0,
      'protein':
          double.tryParse((json['protein_g'] ?? json['protein'] ?? 0).toString()) ?? 0,
      'carbohydrate':
          double.tryParse((json['karbo_g'] ?? json['carbohydrate'] ?? 0).toString()) ?? 0,
      'fat':
          double.tryParse((json['lemak_g'] ?? json['fat'] ?? 0).toString()) ?? 0,
      'updated_at': json['updated_at']?.toString(),
    };
  }

  static Map<String, Object?> _mapSupplementApiToCatalogRow(
    Map<String, dynamic> json,
  ) {
    final name =
        (json['nama_suplemen'] ?? json['name'] ?? '').toString().trim();
    final rawImage = (json['gambar'] ?? json['image'] ?? '').toString().trim();
    return {
      'id': int.parse(json['id'].toString()),
      'name': name,
      'name_lower': name.toLowerCase(),
      'composition': (json['komposisi'] ?? json['composition'])?.toString(),
      'dosage_form': (json['bentuk_sediaan'] ?? json['dosage_form'])?.toString(),
      'packaging': (json['kemasan'] ?? json['packaging'])?.toString(),
      'usage_rule': (json['aturan_pakai'] ?? json['usage_rule'])?.toString(),
      'source': (json['sumber'] ?? json['source'] ?? 'Halodoc').toString(),
      'image_url': rawImage.isEmpty ? null : _normalizeCatalogImagePath(rawImage),
      'updated_at': json['updated_at']?.toString(),
    };
  }

  static String _normalizeCatalogImagePath(String raw) {
    final base = ApiConfig.baseUrl;
    if (base.isNotEmpty && raw.startsWith(base)) {
      final rel = raw.substring(base.length);
      return rel.startsWith('/') ? rel : '/$rel';
    }
    return raw;
  }

  static String _escapeLike(String input) {
    return input
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
  }
}
