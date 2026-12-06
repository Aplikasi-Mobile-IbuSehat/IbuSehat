import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/food.dart';
import 'package:mobile/models/supplement.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/pages/diet/diet_page.dart';
import 'package:mobile/pages/diet/food_detail_page.dart';
import 'package:mobile/pages/diet/supplement_detail_page.dart';
import 'package:mobile/pages/diet/water_intake_page.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/repositories/catalog_repository.dart';
import 'package:mobile/repositories/food_log_repository.dart';
import 'package:mobile/repositories/health_profile_repository.dart';
import 'package:mobile/repositories/supplement_log_repository.dart';
import 'package:mobile/repositories/water_intake_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/supplement_reminder_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _setMockActiveAccount({
  required int userId,
  required String name,
  required String email,
  required String token,
}) async {
  FlutterSecureStorage.setMockInitialValues({'sanctum_token': token});
  SharedPreferences.setMockInitialValues({
    'auth_user_json': jsonEncode({
      'id': userId,
      'name': name,
      'email': email,
      'is_onboarding_done': true,
      'health_data_complete': true,
    }),
    'onboarding_done_${email.toLowerCase()}': true,
  });
  await AuthService.instance.signOut();
  FlutterSecureStorage.setMockInitialValues({'sanctum_token': token});
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    'auth_user_json',
    jsonEncode({
      'id': userId,
      'name': name,
      'email': email,
      'is_onboarding_done': true,
      'health_data_complete': true,
    }),
  );
  // Reload cached user & token from mock storage.
  await AuthService.instance.token;
  await AuthService.instance.currentUser;
}

void main() {
  sqfliteFfiInit();

  late Database testDb;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    testDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await LocalDatabase.instance.initForTest(testDb);
  });

  tearDown(() async {
    SupplementReminderService.instance.testScheduleHandler = null;
    SupplementReminderService.instance.testCancelHandler = null;
    SyncService.instance.dispose();
    await LocalDatabase.instance.close();
  });

  test(
    '1-3 & 5 & 10: Initial multi-page catalog download, resume on failure, reopen without re-download, offline food & supplement search, and incremental catalog update',
    () async {
      bool failPage2Once = true;
      int fullCatalogFetches = 0;
      String currentFoodsVer = 'v1';
      int currentFoodsCount = 3;

      final mockClient = MockClient((request) async {
        final path = request.url.path;
        final q = request.url.queryParameters;

        if (path.endsWith('/catalog/version')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'foods': {
                  'count': currentFoodsCount,
                  'max_id': currentFoodsCount,
                  'max_updated_at': currentFoodsVer == 'v1'
                      ? '2026-11-20 10:00:00'
                      : '2026-11-24 12:00:00',
                  'version': currentFoodsVer,
                },
                'supplements': {
                  'count': 2,
                  'max_id': 2,
                  'max_updated_at': '2026-11-20 10:00:00',
                  'version': 'supp_v1',
                },
              },
            }),
            200,
          );
        }

        if (path.endsWith('/foods')) {
          if (q['updated_since'] != null) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 4,
                    'nama_makanan': 'Daun Katuk Bening',
                    'kategori': 'Sayuran',
                    'kalori_kkal': 59,
                    'protein_g': 6.4,
                    'karbo_g': 5.0,
                    'lemak_g': 2.0,
                    'updated_at': '2026-11-24 12:00:00',
                  },
                ],
                'meta': {
                  'current_page': 1,
                  'last_page': 1,
                  'per_page': 100,
                  'total': 1,
                  'catalog_version': 'v2',
                  'max_updated_at': '2026-11-24 12:00:00',
                },
              }),
              200,
            );
          }

          fullCatalogFetches++;
          final page = int.parse(q['page'] ?? '1');
          if (page == 2 && failPage2Once) {
            failPage2Once = false;
            throw const SocketException('Simulated mid-download disconnect');
          }

          final pageData = page == 1
              ? [
                  {
                    'id': 1,
                    'nama_makanan': 'Apel',
                    'kategori': 'Buah',
                    'kalori_kkal': 52,
                    'protein_g': 0.3,
                    'karbo_g': 13.8,
                    'lemak_g': 0.2,
                    'updated_at': '2026-11-20 10:00:00',
                  },
                  {
                    'id': 2,
                    'nama_makanan': 'Nasi Merah',
                    'kategori': 'Karbohidrat',
                    'kalori_kkal': 216,
                    'protein_g': 5.0,
                    'karbo_g': 44.8,
                    'lemak_g': 1.8,
                    'updated_at': '2026-11-20 10:00:00',
                  },
                ]
              : [
                  {
                    'id': 3,
                    'nama_makanan': 'Ikan Salmon',
                    'kategori': 'Protein',
                    'kalori_kkal': 208,
                    'protein_g': 20.4,
                    'karbo_g': 0.0,
                    'lemak_g': 13.4,
                    'updated_at': '2026-11-20 10:00:00',
                  },
                ];

          return http.Response(
            jsonEncode({
              'success': true,
              'data': pageData,
              'meta': {
                'current_page': page,
                'last_page': 2,
                'per_page': 2,
                'total': 3,
                'catalog_version': 'v1',
                'max_updated_at': '2026-11-20 10:00:00',
              },
            }),
            200,
          );
        }

        if (path.endsWith('/supplements')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 10,
                  'nama_suplemen': 'Asam Folat 400 mcg',
                  'komposisi': 'Folic Acid 400 mcg',
                  'kemasan': '30 tablet',
                  'aturan_pakai': '1 tablet per hari',
                  'sumber': 'Halodoc',
                  'gambar': 'images/suplement/folat.webp',
                  'updated_at': '2026-11-20 10:00:00',
                },
                {
                  'id': 11,
                  'nama_suplemen': 'Vitamin D3 1000 IU',
                  'komposisi': 'Cholecalciferol 1000 IU',
                  'kemasan': '60 tablet',
                  'aturan_pakai': '1 tablet sesudah makan',
                  'sumber': 'Halodoc',
                  'gambar': null,
                  'updated_at': '2026-11-20 10:00:00',
                },
              ],
              'meta': {
                'current_page': 1,
                'last_page': 1,
                'per_page': 100,
                'total': 2,
                'catalog_version': 'supp_v1',
                'max_updated_at': '2026-11-20 10:00:00',
              },
            }),
            200,
          );
        }

        return http.Response('Not found', 404);
      });

      CatalogRepository.instance.httpClient = mockClient;

      // Attempt 1 fails mid-way on page 2 -> must NOT mark initial_sync_completed = 1.
      await CatalogRepository.instance.syncCatalogs();
      final stateAfterFail = await testDb.query(
        'catalog_sync_state',
        where: 'catalog_key = ?',
        whereArgs: ['foods'],
      );
      expect(stateAfterFail.first['initial_sync_completed'], 0);
      expect(stateAfterFail.first['last_completed_page'], 1);

      // Attempt 2 resumes from page 2 (only 1 more foods request) and finishes without duplicates.
      final fetchesBeforeResume = fullCatalogFetches;
      await CatalogRepository.instance.syncCatalogs();
      expect(fullCatalogFetches - fetchesBeforeResume, 1);

      final stateAfterDone = await testDb.query(
        'catalog_sync_state',
        where: 'catalog_key = ?',
        whereArgs: ['foods'],
      );
      expect(stateAfterDone.first['initial_sync_completed'], 1);

      // Reopen app with unchanged server version -> zero full catalog fetches.
      await CatalogRepository.instance.syncCatalogs();
      expect(fullCatalogFetches - fetchesBeforeResume, 1);

      // Simulate complete offline mode -> search foods & supplements purely from SQLite.
      CatalogRepository.instance.httpClient = MockClient((_) async {
        throw const SocketException('Device offline');
      });

      final apelResults = await CatalogRepository.instance.searchFoods('apel');
      expect(apelResults.length, 1);
      expect(apelResults.first.name, 'Apel');
      expect(apelResults.first.kcal, 52.0);
      expect(apelResults.first.protein, 0.3);
      expect(apelResults.first.carbs, 13.8);
      expect(apelResults.first.fat, 0.2);

      final suppResults =
          await CatalogRepository.instance.searchSupplements('folat');
      expect(suppResults.length, 1);
      expect(suppResults.first.name, 'Asam Folat 400 mcg');
      expect(suppResults.first.composition, 'Folic Acid 400 mcg');
      expect(suppResults.first.packaging, '30 tablet');

      // Failed update while offline must NOT delete local catalog.
      await CatalogRepository.instance.syncCatalogs();
      expect((await CatalogRepository.instance.searchFoods('salmon')).length, 1);

      // Server catalog updates to v2 -> incremental delta fetches only new item.
      currentFoodsVer = 'v2';
      currentFoodsCount = 4;
      CatalogRepository.instance.httpClient = mockClient;
      await CatalogRepository.instance.syncCatalogs();
      expect(fullCatalogFetches - fetchesBeforeResume, 1);

      final katuk = await CatalogRepository.instance.searchFoods('katuk');
      expect(katuk.length, 1);
      expect(katuk.first.kcal, 59.0);
    },
  );

  testWidgets(
    '4: Offline portion adjustment and nutrition calculation on FoodDetailPage (Apel 150g)',
    (tester) async {
      Food? savedResult;
      final apel = Food(
        id: '1',
        catalogId: 1,
        name: 'Apel',
        weight: 100,
        kcal: 52,
        protein: 0.3,
        carbs: 13.8,
        fat: 0.2,
        category: 'Buah-buahan',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  savedResult = await Navigator.push<Food>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FoodDetailPage(food: apel),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '150');
      await tester.pump();

      expect(find.text('78'), findsOneWidget); // 52 * 1.5 = 78 kkal
      expect(find.text('20.7 g'), findsOneWidget); // 13.8 * 1.5 = 20.7g carbs

      await tester.tap(find.text('Simpan ke Catatan Makanan'));
      await tester.pumpAndSettle();

      expect(savedResult, isNotNull);
      expect(savedResult!.weight, closeTo(150.0, 0.001));
      expect(savedResult!.kcal, closeTo(78.0, 0.001));
      expect(savedResult!.protein, closeTo(0.45, 0.001));
      expect(savedResult!.carbs, closeTo(20.7, 0.001));
      expect(savedResult!.fat, closeTo(0.3, 0.001));
      expect(savedResult!.catalogId, 1);
    },
  );

  test(
    '6-8 & 11-13: Offline food, water, and supplement logging; sync failure mid-flight; retry recovery; and zero duplicate transactions via client_uuid',
    () async {
      await _setMockActiveAccount(
        userId: 101,
        name: 'Ibu Ani',
        email: 'ani@example.com',
        token: 'token_ani',
      );

      // Record Food, Water (+500ml then -250ml), and Supplement while offline.
      final loggedFood = await FoodLogRepository.instance.addLog(
        userId: 101,
        food: Food(
          id: '1',
          catalogId: 1,
          name: 'Apel',
          weight: 150,
          kcal: 78,
          protein: 0.45,
          carbs: 20.7,
          fat: 0.3,
          category: 'Buah',
        ),
      );
      expect(loggedFood.syncStatus, SyncStatus.pending);
      expect(loggedFood.localId, isNotEmpty);

      final afterAddWater = await WaterIntakeRepository.instance.addWater(
        userId: 101,
        amountMl: 500,
      );
      expect(afterAddWater.waterIntake, 500);

      final afterReduceWater = await WaterIntakeRepository.instance.reduceWater(
        userId: 101,
        amountMl: 250,
      );
      expect(afterReduceWater.waterIntake, 250);

      final loggedSupp = await SupplementLogRepository.instance.addLog(
        userId: 101,
        supplement: Supplement(
          id: '10',
          name: 'Asam Folat 400 mcg',
          composition: 'Folic Acid 400 mcg',
          packaging: '30 tablet',
          rules: '1 tablet per hari',
          isTaken: true,
          reminderTime: const TimeOfDay(hour: 8, minute: 0),
        ),
      );
      expect(loggedSupp.syncStatus, SyncStatus.pending);

      // Simulate connection drop mid-sync: /test succeeds, food POST succeeds on server BUT client times out on first try, then server deduplicates on retry!
      final serverStoredByUuid = <String, int>{};
      int nextServerId = 500;
      bool dropAfterServerReceivesFirstFood = true;

      SyncService.instance.httpClient = MockClient((request) async {
        final path = request.url.path;

        if (path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }

        if (path.endsWith('/food-logs') && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final uuid = body['client_uuid'] as String;
          final id = serverStoredByUuid.putIfAbsent(uuid, () => nextServerId++);
          if (dropAfterServerReceivesFirstFood) {
            dropAfterServerReceivesFirstFood = false;
            throw const SocketException('Connection dropped before 201 arrived');
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'deduplicated': true,
              'data': {'id': id, ...body},
            }),
            200,
          );
        }

        if (path.contains('/water-intake/') && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final uuid = body['client_uuid'] as String;
          final id = serverStoredByUuid.putIfAbsent(uuid, () => nextServerId++);
          return http.Response(
            jsonEncode({
              'success': true,
              'water_intake': 250,
              'goal_intake': 2000,
              'total_ml': 250,
              'data': {'id': id},
            }),
            200,
          );
        }

        if (path.endsWith('/supplement-logs') && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final uuid = body['client_uuid'] as String;
          final id = serverStoredByUuid.putIfAbsent(uuid, () => nextServerId++);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': id, ...body},
            }),
            201,
          );
        }

        // Empty history pages so history migration marks done cleanly.
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [],
              'meta': {'current_page': 1, 'last_page': 1, 'total': 0},
            }),
            200,
          );
        }

        return http.Response('{}', 200);
      });

      // Run 1: drops mid-sync on food log -> local data stays safe and marked failed for retry.
      await SyncService.instance.syncAll(includeCatalog: false);
      final foodsMid = await FoodLogRepository.instance.getLogsForDate(101);
      expect(foodsMid.length, 1);
      expect(foodsMid.first.syncStatus, SyncStatus.failed);

      // Run 2: server available again -> retries with identical client_uuid -> deduplicated, all synced!
      await SyncService.instance.syncAll(includeCatalog: false);

      final foodsSynced = await FoodLogRepository.instance.getLogsForDate(101);
      expect(foodsSynced.length, 1);
      expect(foodsSynced.first.syncStatus, SyncStatus.synced);
      expect(foodsSynced.first.serverId, 500);

      final suppsSynced = await SupplementLogRepository.instance.getLogs(101);
      expect(suppsSynced.length, 1);
      expect(suppsSynced.first.syncStatus, SyncStatus.synced);

      // Server received exactly 4 unique UUIDs (1 food + 2 water ops + 1 supplement), zero duplicates!
      expect(serverStoredByUuid.length, 4);
      expect(SyncService.instance.stateNotifier.value.pendingCount, 0);
      expect(SyncService.instance.stateNotifier.value.failedCount, 0);
    },
  );

  test(
    '9 & 14: Resumable paginated initial history migration and strict account isolation on logout / account switch',
    () async {
      await _setMockActiveAccount(
        userId: 1,
        name: 'Akun Satu',
        email: 'satu@example.com',
        token: 'token_user_1',
      );

      // User 1 creates an offline pending food log, then logs out BEFORE syncing!
      await FoodLogRepository.instance.addLog(
        userId: 1,
        food: Food(
          id: '2',
          catalogId: 2,
          name: 'Nasi Merah Akun 1',
          weight: 200,
          kcal: 432,
        ),
      );

      // Logout must NOT delete User 1's pending transaction.
      await AuthService.instance.signOut();
      final user1PendingAfterLogout =
          await FoodLogRepository.instance.getLogsForDate(1);
      expect(user1PendingAfterLogout.length, 1);
      expect(user1PendingAfterLogout.first.syncStatus, SyncStatus.pending);

      // User 2 logs in -> must see ZERO logs from User 1, and User 1's pending log must NEVER be sent with User 2's token!
      await _setMockActiveAccount(
        userId: 2,
        name: 'Akun Dua',
        email: 'dua@example.com',
        token: 'token_user_2',
      );

      expect(await FoodLogRepository.instance.getLogsForDate(2), isEmpty);

      final sentAuthHeaders = <String>[];
      int historyFoodRequestsForUser2 = 0;
      bool interruptPage2Once = true;

      SyncService.instance.httpClient = MockClient((request) async {
        final auth = request.headers['Authorization'] ?? '';
        if (request.method == 'POST') {
          sentAuthHeaders.add(auth);
        }

        final path = request.url.path;
        final q = request.url.queryParameters;

        if (path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }

        if (path.endsWith('/food-logs') && q['all'] == '1') {
          historyFoodRequestsForUser2++;
          final page = int.parse(q['page'] ?? '1');
          if (page == 2 && interruptPage2Once) {
            interruptPage2Once = false;
            throw const SocketException('History interrupted at page 2');
          }
          final item = page == 1
              ? {
                  'id': 901,
                  'user_id': 2,
                  'nama_makanan': 'Sup Ayam Lama',
                  'weight': 100,
                  'kcal': 75,
                  'protein': 7.4,
                  'carbs': 4.8,
                  'fat': 2.8,
                  'category': 'Makanan Ibu',
                  'created_at': '2026-11-10T08:00:00.000Z',
                }
              : {
                  'id': 902,
                  'user_id': 2,
                  'nama_makanan': 'Alpukat Hari Ini',
                  'weight': 100,
                  'kcal': 160,
                  'protein': 2.0,
                  'carbs': 8.5,
                  'fat': 14.7,
                  'category': 'Buah',
                  'created_at': DateTime.now().toIso8601String(),
                };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [item],
              'meta': {'current_page': page, 'last_page': 2, 'total': 2},
            }),
            200,
          );
        }

        return http.Response(
          jsonEncode({
            'success': true,
            'data': [],
            'meta': {'current_page': 1, 'last_page': 1, 'total': 0},
          }),
          200,
        );
      });

      // First sync for User 2: does NOT push User 1's pending item, and history interrupts at page 2.
      await SyncService.instance.syncAll(includeCatalog: false);
      expect(sentAuthHeaders, isEmpty);

      // Second sync for User 2: resumes from page 2 (only 1 more food history call) and marks history completed.
      final callsBeforeResume = historyFoodRequestsForUser2;
      await SyncService.instance.syncAll(includeCatalog: false);
      expect(historyFoodRequestsForUser2 - callsBeforeResume, 1);

      final user2Today = await FoodLogRepository.instance.getLogsForDate(2);
      expect(user2Today.length, 1);
      expect(user2Today.first.name, 'Alpukat Hari Ini');
      expect(user2Today.first.syncStatus, SyncStatus.synced);

      final user2Old = await FoodLogRepository.instance.getLogsForDate(
        2,
        date: DateTime(2026, 11, 10),
      );
      expect(user2Old.length, 1);
      expect(user2Old.first.name, 'Sup Ayam Lama');

      // Third sync for User 2: initial history already completed -> 0 history calls!
      await SyncService.instance.syncAll(includeCatalog: false);
      expect(historyFoodRequestsForUser2 - callsBeforeResume, 1);

      // User 1's pending log is STILL untouched for User 1!
      final user1StillPending =
          await FoodLogRepository.instance.getLogsForDate(1);
      expect(user1StillPending.length, 1);
      expect(user1StillPending.first.name, 'Nasi Merah Akun 1');
      expect(user1StillPending.first.syncStatus, SyncStatus.pending);
    },
  );

  testWidgets(
    '15: Per-item sync labels (Pending, Syncing, Failed + retry, Synced hidden) cause zero layout shift and zero global sync banners on relog/retry',
    (tester) async {
      late String localId;
      await tester.runAsync(() async {
        await _setMockActiveAccount(
          userId: 77,
          name: 'Ibu Sari',
          email: 'sari@example.com',
          token: 'token_sari',
        );

        final addedFood = await FoodLogRepository.instance.addLog(
          userId: 77,
          food: Food(
            id: '1',
            catalogId: 1,
            name: 'Pisang Ambon',
            weight: 120,
            kcal: 108,
            protein: 1.3,
            carbs: 27.4,
            fat: 0.4,
            category: 'Buah',
          ),
        );
        localId = addedFood.localId!;
      });

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ProgressProvider(),
          child: const MaterialApp(
            home: DietPage(),
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump();

      // Global sync banners must never exist, even when SyncService reports active migration/sync on relog.
      SyncService.instance.stateNotifier.value = const SyncStateSummary(
        isSyncing: true,
        isMigratingHistory: true,
        pendingCount: 3,
      );
      await tester.pump();

      expect(find.textContaining('Menyinkronkan riwayat akun'), findsNothing);
      expect(find.textContaining('Menyinkronkan catatan ke server'), findsNothing);
      expect(find.textContaining('Koneksi ke server terputus'), findsNothing);

      final summaryTopPending =
          tester.getTopLeft(find.text('KALORI HARI INI')).dy;
      final rowFinder = find
          .ancestor(
            of: find.text('Pisang Ambon'),
            matching: find.byType(InkWell),
          )
          .first;
      final rowSizePending = tester.getSize(rowFinder);

      // 1. Pending state shows 'Menunggu sync'.
      expect(find.textContaining('Menunggu sync'), findsOneWidget);

      // 2. Syncing state shows 'Menyinkronkan' with zero height or Y-position change.
      await tester.runAsync(() async {
        await testDb.update(
          'food_logs_local',
          {'sync_status': SyncStatus.syncing.value},
          where: 'local_id = ?',
          whereArgs: [localId],
        );
        FoodLogRepository.instance.notifyChanged();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(find.textContaining('Menyinkronkan'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('KALORI HARI INI')).dy,
        equals(summaryTopPending),
      );
      expect(tester.getSize(rowFinder).height, equals(rowSizePending.height));

      // 3. Failed state shows 'Gagal sync · Coba lagi' with zero height or Y-position change.
      await tester.runAsync(() async {
        await testDb.update(
          'food_logs_local',
          {'sync_status': SyncStatus.failed.value, 'retry_count': 2},
          where: 'local_id = ?',
          whereArgs: [localId],
        );
        FoodLogRepository.instance.notifyChanged();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(find.textContaining('Gagal sync'), findsOneWidget);
      expect(find.textContaining('Coba lagi'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('KALORI HARI INI')).dy,
        equals(summaryTopPending),
      );
      expect(tester.getSize(rowFinder).height, equals(rowSizePending.height));

      // 4. Tapping inline retry syncs to server -> Synced hides label cleanly with zero layout shift.
      SyncService.instance.httpClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }
        if (path.endsWith('/food-logs') && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 888, ...body},
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [],
            'meta': {'current_page': 1, 'last_page': 1, 'total': 0},
          }),
          200,
        );
      });

      await tester.runAsync(() async {
        await tester.tap(find.textContaining('Gagal sync'));
        while (SyncService.instance.stateNotifier.value.isSyncing) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump();

      expect(find.textContaining('Menunggu sync'), findsNothing);
      expect(find.textContaining('Menyinkronkan'), findsNothing);
      expect(find.textContaining('Gagal sync'), findsNothing);
      expect(
        tester.getTopLeft(find.text('KALORI HARI INI')).dy,
        equals(summaryTopPending),
      );
      expect(tester.getSize(rowFinder).height, equals(rowSizePending.height));

      ConnectivityService.instance.reportSuccess();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  test(
    '16: Offline local supplement reminders schedule daily notifications, skip today when marked taken, and cancel on delete or logout',
    () async {
      final scheduledById = <int, ScheduledReminderRecord>{};
      final cancelledIds = <int>[];

      SupplementReminderService.instance.testScheduleHandler = (record) async {
        scheduledById[record.id] = record;
      };
      SupplementReminderService.instance.testCancelHandler = (id) async {
        scheduledById.remove(id);
        cancelledIds.add(id);
      };

      await _setMockActiveAccount(
        userId: 55,
        name: 'Ibu Dina',
        email: 'dina@example.com',
        token: 'token_dina',
      );

      final futureHour = (DateTime.now().hour + 1) % 24;
      final logged = await SupplementLogRepository.instance.addLog(
        userId: 55,
        supplement: Supplement(
          id: '10',
          name: 'Kalsium Laktat',
          isTaken: false,
          reminderTime: TimeOfDay(hour: futureHour, minute: 30),
        ),
      );

      expect(scheduledById.length, 1);
      final firstRecord = scheduledById.values.first;
      expect(firstRecord.title, 'Waktunya Minum Suplemen!');
      expect(
        firstRecord.body,
        'Jangan lupa minum Kalsium Laktat sekarang.',
      );

      // Marking taken today reschedules next alarm to tomorrow so user is not reminded again today.
      final now = DateTime(2026, 11, 25, 7, 0);
      final nextWhenUntaken = SupplementReminderService.computeNextTrigger(
        reminderTime: const TimeOfDay(hour: 8, minute: 0),
        isTaken: false,
        updatedAt: now,
        now: now,
      );
      final nextWhenTaken = SupplementReminderService.computeNextTrigger(
        reminderTime: const TimeOfDay(hour: 8, minute: 0),
        isTaken: true,
        updatedAt: now,
        now: now,
      );
      expect(nextWhenUntaken, DateTime(2026, 11, 25, 8, 0));
      expect(nextWhenTaken, DateTime(2026, 11, 26, 8, 0));

      // Updating isTaken = true updates the scheduled local notification.
      final updated = await SupplementLogRepository.instance.updateLog(
        userId: 55,
        supplement: logged.copyWith(isTaken: true),
      );
      expect(updated, isNotNull);
      expect(scheduledById.length, 1);

      // Deleting the supplement cancels its local notification.
      await SupplementLogRepository.instance.deleteLog(
        userId: 55,
        supplement: updated!,
      );
      expect(scheduledById, isEmpty);
      expect(cancelledIds, isNotEmpty);

      // Re-adding and signing out cancels all active supplement reminders.
      await SupplementLogRepository.instance.addLog(
        userId: 55,
        supplement: Supplement(
          id: '11',
          name: 'Zat Besi',
          isTaken: false,
          reminderTime: const TimeOfDay(hour: 9, minute: 0),
        ),
      );
      expect(scheduledById.length, 1);

      await AuthService.instance.signOut();
      expect(scheduledById, isEmpty);
    },
  );

  test(
    '17: Offline-first Health Profile saves locally while offline, unlocks HealthGate immediately, isolates accounts, and syncs to Laravel when online',
    () async {
      await _setMockActiveAccount(
        userId: 301,
        name: 'Ibu Nadia',
        email: 'nadia@example.com',
        token: 'token_nadia',
      );

      // Save health data while completely offline.
      final savedOffline = await HealthProfileRepository.instance
          .saveLocalProfile(
        userId: 301,
        height: 162,
        weight: 64.5,
        targetWeight: 56,
        age: 29,
        deliveryDate: '2026-08-15',
      );
      await AuthService.instance.setHealthDataComplete(savedOffline.isComplete);

      expect(savedOffline.isComplete, isTrue);
      expect(savedOffline.syncStatus, SyncStatus.pending);
      expect(AuthService.instance.healthDataCompleteSync, isTrue);

      // Server response while local is still pending must NOT overwrite local unsynced edits.
      final afterStaleServer = await HealthProfileRepository.instance
          .upsertFromServer(301, {
        'height': 155,
        'weight': 70,
        'target_weight': 60,
        'age': 30,
        'delivery_date': '2025-01-01',
      });
      expect(afterStaleServer!.height, 162);
      expect(afterStaleServer.weight, 64.5);
      expect(afterStaleServer.syncStatus, SyncStatus.pending);

      // Account switch isolates health data.
      await _setMockActiveAccount(
        userId: 302,
        name: 'Ibu Rina',
        email: 'rina@example.com',
        token: 'token_rina',
      );
      expect(await HealthProfileRepository.instance.getProfile(302), isNull);

      // Switch back to Account 301 and sync to server when connection returns.
      await _setMockActiveAccount(
        userId: 301,
        name: 'Ibu Nadia',
        email: 'nadia@example.com',
        token: 'token_nadia',
      );

      Map<String, dynamic>? receivedProfilePut;
      SyncService.instance.httpClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }
        if (path.endsWith('/profile') && request.method == 'PUT') {
          receivedProfilePut =
              jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {...receivedProfilePut!, 'health_data_complete': true},
            }),
            200,
          );
        }
        if (path.endsWith('/profile') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'height': 162,
                'weight': 64.5,
                'target_weight': 56,
                'age': 29,
                'delivery_date': '2026-08-15',
                'health_data_complete': true,
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [],
            'meta': {'current_page': 1, 'last_page': 1, 'total': 0},
          }),
          200,
        );
      });

      await SyncService.instance.syncAll(includeCatalog: false);

      expect(receivedProfilePut, isNotNull);
      expect(receivedProfilePut!['height'], 162.0);
      expect(receivedProfilePut!['weight'], 64.5);
      expect(receivedProfilePut!['target_weight'], 56.0);
      expect(receivedProfilePut!['age'], 29);
      expect(receivedProfilePut!['delivery_date'], '2026-08-15');

      final syncedProfile =
          await HealthProfileRepository.instance.getProfile(301);
      expect(syncedProfile!.syncStatus, SyncStatus.synced);
    },
  );

  testWidgets(
    '18: Sticky save/add buttons on FoodDetailPage, WaterIntakePage, and SupplementDetailPage stay 100% stationary when soft keyboard animates open and closed',
    (tester) async {
      Future<void> verifyStationaryAcrossKeyboardFrames({
        required Widget page,
        required String buttonLabel,
      }) async {
        Widget buildWithMediaQuery({
          required double paddingBottom,
          required double viewInsetsBottom,
        }) {
          return MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(390, 844),
                viewPadding: const EdgeInsets.only(top: 44, bottom: 34),
                padding: EdgeInsets.only(top: 44, bottom: paddingBottom),
                viewInsets: EdgeInsets.only(bottom: viewInsetsBottom),
              ),
              child: page,
            ),
          );
        }

        // Frame 1: Keyboard closed (padding.bottom == viewPadding.bottom == 34).
        await tester.pumpWidget(
          buildWithMediaQuery(paddingBottom: 34, viewInsetsBottom: 0),
        );
        await tester.pump();
        final yClosed = tester.getTopLeft(find.text(buttonLabel)).dy;

        // Frame 2: Keyboard animating halfway (padding.bottom shrinks to 10).
        await tester.pumpWidget(
          buildWithMediaQuery(paddingBottom: 10, viewInsetsBottom: 160),
        );
        await tester.pump();
        final yMidOpen = tester.getTopLeft(find.text(buttonLabel)).dy;

        // Frame 3: Keyboard fully open (padding.bottom consumed to 0).
        await tester.pumpWidget(
          buildWithMediaQuery(paddingBottom: 0, viewInsetsBottom: 320),
        );
        await tester.pump();
        final yOpen = tester.getTopLeft(find.text(buttonLabel)).dy;

        // Frame 4: Keyboard dismissed again.
        await tester.pumpWidget(
          buildWithMediaQuery(paddingBottom: 34, viewInsetsBottom: 0),
        );
        await tester.pump();
        final yReclosed = tester.getTopLeft(find.text(buttonLabel)).dy;

        expect(yMidOpen, equals(yClosed));
        expect(yOpen, equals(yClosed));
        expect(yReclosed, equals(yClosed));
      }

      await verifyStationaryAcrossKeyboardFrames(
        page: FoodDetailPage(
          food: Food(
            id: '1',
            catalogId: 1,
            name: 'Apel',
            weight: 100,
            kcal: 52,
          ),
        ),
        buttonLabel: 'Simpan ke Catatan Makanan',
      );

      await verifyStationaryAcrossKeyboardFrames(
        page: WaterIntakePage(
          currentIntake: 500,
          goalIntake: 2000,
          onAddWater: (_) {},
        ),
        buttonLabel: 'Simpan Catatan Air',
      );

      await verifyStationaryAcrossKeyboardFrames(
        page: SupplementDetailPage(
          supplement: Supplement(
            id: '10',
            name: 'Asam Folat',
          ),
        ),
        buttonLabel: 'Tambahkan ke Suplemen Saya',
      );
    },
  );
}
