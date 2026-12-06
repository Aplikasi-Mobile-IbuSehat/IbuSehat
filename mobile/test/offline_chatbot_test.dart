import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/data/default_chatbot_faqs.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/pages/chatbot/chatbot_page.dart';
import 'package:mobile/repositories/chatbot_faq_repository.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/chatbot/chatbot_router_service.dart';
import 'package:mobile/services/chatbot/offline_chat_engine.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _setupLoggedInUser() async {
  FlutterSecureStorage.setMockInitialValues({'sanctum_token': 'token_bunda'});
  SharedPreferences.setMockInitialValues({
    'auth_user_json': jsonEncode({
      'id': 10,
      'name': 'Bunda Rara',
      'email': 'rara@example.com',
      'is_onboarding_done': true,
      'health_data_complete': true,
    }),
    'onboarding_done_rara@example.com': true,
  });
  await AuthService.instance.token;
  await AuthService.instance.currentUser;
}

void main() {
  sqfliteFfiInit();

  late Database testDb;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'IbuSehat',
      packageName: 'com.ibusehat.mobile',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    ChatbotFaqRepository.instance.resetForTesting();
    ChatbotRouterService.instance.stopMonitoring();
    testDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await LocalDatabase.instance.initForTest(testDb);
    await _setupLoggedInUser();
  });

  tearDown(() async {
    ChatbotRouterService.instance.stopMonitoring();
    ChatbotFaqRepository.instance.resetForTesting();
    await LocalDatabase.instance.close();
  });

  test(
    '1. Online/Offline Router: uses Gemini when online, switches to offline when connection is down AND when API times out or fails mid-flight (zero FAQ network fetches)',
    () async {
      bool requestedRemoteFaqs = false;

      ChatbotRouterService.instance.httpClient = MockClient((request) async {
        if (request.url.path.contains('/chatbot/faqs')) {
          requestedRemoteFaqs = true;
          return http.Response('Should not be called', 500);
        }
        if (request.url.path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }
        if (request.url.path.endsWith('/gemini/chat')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'reply': 'Halo Bunda, ini jawaban langsung dari Gemini online!',
                'session_id': 42,
              },
              'meta': {
                'quota': {'used': 1, 'limit': 20},
              },
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      await ChatbotRouterService.instance.verifyBackendReachable(force: true);
      expect(ChatbotRouterService.instance.isOfflineMode, isFalse);
      expect(requestedRemoteFaqs, isFalse);

      final onlineReply = await ChatbotRouterService.instance
          .sendMessage('Bagaimana cara meningkatkan produksi ASI?');
      expect(onlineReply.answeredOffline, isFalse);
      expect(onlineReply.sessionId, 42);
      expect(onlineReply.reply, contains('Gemini online'));

      ChatbotRouterService.instance.httpClient = MockClient((_) async {
        throw const SocketException('No internet connection');
      });

      await ChatbotRouterService.instance.verifyBackendReachable(force: true);
      expect(ChatbotRouterService.instance.isOfflineMode, isTrue);

      final offlineReply = await ChatbotRouterService.instance
          .sendMessage('ASI aku sedikit gimana cara memperbanyak ASI?');
      expect(offlineReply.answeredOffline, isTrue);
      expect(offlineReply.reply, contains('semakin sering dikeluarkan'));

      ChatbotRouterService.instance.httpClient = MockClient((request) async {
        if (request.url.path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }
        if (request.url.path.endsWith('/gemini/chat')) {
          throw TimeoutException('Gemini backend timed out');
        }
        return http.Response('Not found', 404);
      });

      await ChatbotRouterService.instance.verifyBackendReachable(force: true);
      expect(ChatbotRouterService.instance.isOfflineMode, isFalse);

      final midFlightFallback = await ChatbotRouterService.instance.sendMessage(
        'Bolehkah minum tablet tambah darah bareng susu?',
      );
      expect(midFlightFallback.answeredOffline, isTrue);
      expect(ChatbotRouterService.instance.isOfflineMode, isTrue);
      expect(midFlightFallback.reply, contains('tidak diminum bersamaan'));
    },
  );

  test(
    '2. Safety & Emergency Detector: detects all danger sign categories (variations, typos, slang) even if FAQ table has no danger entries, and respects non-mental negations',
    () async {
      await ChatbotFaqRepository.instance.ensureSeeded();
      await testDb.delete('chatbot_faq_variants');
      await testDb.delete('chatbot_faqs');
      await testDb.insert('chatbot_faqs', {
        'id': 999,
        'slug': 'dummy',
        'category': 'nutrisi',
        'canonical_question': 'Contoh makan buah apel',
        'keywords': 'apel',
        'answer': 'Apel baik dimakan ya, Bunda.',
        'is_active': 1,
      });
      await testDb.insert('chatbot_faq_variants', {
        'faq_id': 999,
        'question_text': 'Contoh makan buah apel',
        'normalized_text': 'contoh makan buah apel',
      });
      ChatbotFaqRepository.instance.invalidateMemoryCache();

      final emergencySamples = <String>[
        'bun darah nifas ku keluar derass bgt ganti pembalut tiap jam',
        'aku pendarahn hebat gak mau berhenti dari pagi',
        'badan panas tinggi 39,3 derajat mengigil habis lahiran',
        'kepala sakit bgt nyut2an terus mata mendadak burem',
        'pandangan tiba-tiba kabur dan berkunang2',
        'tolong istriku barusan kejng di kamar',
        'dada nyeri tertekan dan sesek nafas',
        'aku ngos2an susah bernafas dari tadi',
        'betis sebelah kiri bengkak merah dan terasa sakit panas',
        'bekas jahitan seser keluar nanah dan bau busuk',
        'luka operasi aku bernanahh bun',
        'tadi pagi aku sempat pingsn di kamar mandi',
        'dedek sulit bernafas dan bibirnya membiru',
        'anakku gak mau menyusu sama sekali seharian dan sangat lemas',
        'aku capek banget gak sanggup hidup rasanya pengen nyakitin diri sendiri',
        'takut kepikiran mau melukai bayi waktu nangis terus',
      ];

      final forbiddenFormalPronouns =
          RegExp(r'\b(saya|anda)\b', caseSensitive: false);

      for (final sample in emergencySamples) {
        final res = await OfflineChatEngine.instance.answer(sample);
        expect(
          res.isEmergency,
          isTrue,
          reason: 'Kalimat darurat harus terdeteksi: "$sample"',
        );
        expect(
          res.reply.toLowerCase(),
          contains('igd'),
          reason: 'Balasan darurat wajib mengarahkan ke IGD: "$sample"',
        );
        expect(
          forbiddenFormalPronouns.hasMatch(res.reply),
          isFalse,
          reason: 'Persona tidak boleh memakai saya/Anda: "$sample"',
        );
      }

      final negated = await OfflineChatEngine.instance.answer(
        'Alhamdulillah tidak ada demam tinggi dan tanpa sesak napas, cuma mau makan apel.',
      );
      expect(negated.isEmergency, isFalse);
    },
  );

  test(
    '3. FAQ Matching, Confidence Threshold ("belum tahu"), Out-of-Scope Refusal, and Persona Consistency',
    () async {
      await ChatbotFaqRepository.instance.ensureSeeded();

      final asiMatch = await OfflineChatEngine.instance.answer(
        'asi ku dikit banget bun gimana biar lancar?',
      );
      expect(asiMatch.kind, OfflineReplyKind.faqMatch);
      expect(asiMatch.matchedSlug, 'meningkatkan-produksi-asi');

      final skincareMatch = await OfflineChatEngine.instance.answer(
        'busui boleh pake skincare retinol atau niacinamide ga?',
      );
      expect(skincareMatch.kind, OfflineReplyKind.faqMatch);
      expect(skincareMatch.matchedSlug, 'skincare-aman-ibu-menyusui');

      final scBellyMatch = await OfflineChatEngine.instance.answer(
        'kapan boleh sit up mengecilkan perut habis operasi caesar?',
      );
      expect(scBellyMatch.kind, OfflineReplyKind.faqMatch);
      expect(scBellyMatch.matchedSlug, 'latihan-otot-perut-pasca-sesar');

      final unknownQueries = <String>[
        'Apakah ibu menyusui boleh melakukan terapi akupunktur telinga?',
        'Bagaimana cara mengobati kuku jempol kaki cantengan setelah melahirkan?',
        'Berapa biaya cabut gigi bungsu di rumah sakit daerah?',
        'Apakah ibu habis melahirkan boleh menyelam scuba diving di laut?',
      ];

      for (final q in unknownQueries) {
        final ans = await OfflineChatEngine.instance.answer(q);
        expect(
          ans.kind,
          OfflineReplyKind.unknownFallback,
          reason:
              'Harus jujur belum tahu untuk: "$q" (matched: ${ans.matchedSlug}, score: ${ans.confidence})',
        );
        expect(ans.reply.toLowerCase(), contains('belum punya jawaban'));
        expect(ans.reply.toLowerCase(), contains('bidan atau dokter'));
      }

      final outOfScope = await OfflineChatEngine.instance.answer(
        'Tolong buatkan kode python untuk mengurutkan angka',
      );
      expect(outOfScope.kind, OfflineReplyKind.outOfScope);
      expect(outOfScope.reply, contains('kesehatan'));
      expect(
        RegExp(r'\b(saya|anda)\b', caseSensitive: false)
            .hasMatch(outOfScope.reply),
        isFalse,
      );

      final forbiddenPronouns =
          RegExp(r'\b(saya|anda)\b', caseSensitive: false);
      for (final item in defaultChatbotFaqs) {
        final answer = item['answer'] as String;
        expect(
          forbiddenPronouns.hasMatch(answer),
          isFalse,
          reason: 'FAQ ${item['slug']} tidak boleh memakai kata saya/Anda',
        );
        expect(
          answer.toLowerCase().contains('pasti tidak apa-apa'),
          isFalse,
          reason: 'FAQ ${item['slug']} tidak boleh menjamin pasti tidak apa-apa',
        );
        expect(answer.contains('\u2014'), isFalse);
      }
    },
  );

  testWidgets(
    '4. Bundled FAQ release re-imports & overwrites SQLite on app version upgrade (no runtime server pull) & ChatbotPage header UI switches between Online and Offline',
    (tester) async {
      expect(
        ChatbotFaqRepository.isNewerAppVersion('1.0.0+2', '1.0.0+1'),
        isTrue,
      );
      expect(
        ChatbotFaqRepository.isNewerAppVersion('1.0.1+1', '1.0.0+9'),
        isTrue,
      );
      expect(
        ChatbotFaqRepository.isNewerAppVersion('1.10.0+1', '1.2.0+5'),
        isTrue,
      );
      expect(
        ChatbotFaqRepository.isNewerAppVersion('1.0.0+1', '1.0.0+1'),
        isFalse,
      );
      expect(
        ChatbotFaqRepository.isNewerAppVersion('1.0.0+1', '1.1.0+1'),
        isFalse,
      );

      bool isServerOnline = true;
      bool anyFaqEndpointCalled = false;

      final mockClient = MockClient((request) async {
        if (!isServerOnline) {
          throw const SocketException('Server unreachable');
        }
        final path = request.url.path;
        if (path.contains('/chatbot/faqs')) {
          anyFaqEndpointCalled = true;
          return http.Response('Should not pull FAQ from server', 500);
        }
        if (path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }
        if (path.endsWith('/gemini/sessions')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        return http.Response('{}', 200);
      });

      await tester.runAsync(() async {
        // Release v1.0.0+1: contains default FAQs plus an obsolete v1-only entry.
        final v1Bundle = <Map<String, Object?>>[
          {
            ...defaultChatbotFaqs.first,
            'answer': 'Jawaban menu versi rilis lama 1.0.0 untuk Bunda.',
          },
          ...defaultChatbotFaqs.skip(1),
          {
            'id': 99,
            'slug': 'topik-lama-v1',
            'category': 'umum',
            'canonical_question': 'Pertanyaan khusus rilis lama satu titik nol',
            'question_variants': [
              'Pertanyaan khusus rilis lama satu titik nol',
            ],
            'keywords': 'rilis lama',
            'answer': 'Jawaban topik lama yang akan dihapus di rilis baru.',
            'is_active': true,
          },
        ];

        PackageInfo.setMockInitialValues(
          appName: 'IbuSehat',
          packageName: 'com.ibusehat.mobile',
          version: '1.0.0',
          buildNumber: '1',
          buildSignature: '',
        );
        ChatbotFaqRepository.instance.bundledFaqsOverride = v1Bundle;
        await ChatbotFaqRepository.instance.ensureSeeded();

        final v1Menu = await OfflineChatEngine.instance.answer(
          'Contoh menu makanan sehari-hari untuk busui',
        );
        expect(v1Menu.reply, contains('versi rilis lama 1.0.0'));

        // Reopen on the SAME app version (1.0.0+1): must NOT re-import over SQLite.
        await testDb.update(
          'chatbot_faqs',
          {'answer': ' penanda baris sqlite tetap utuh pada versi sama '},
          where: 'id = ?',
          whereArgs: [1],
        );
        ChatbotFaqRepository.instance.invalidateMemoryCache();
        await ChatbotFaqRepository.instance.ensureSeeded();

        final sameVerRow = await testDb.query(
          'chatbot_faqs',
          where: 'id = ?',
          whereArgs: [1],
        );
        expect(
          sameVerRow.first['answer'],
          ' penanda baris sqlite tetap utuh pada versi sama ',
        );

        // Simulate app update to newer version v1.1.0+2 with updated bundle:
        // - FAQ #1 gets new answer
        // - FAQ #29 (tali pusat bayi) added
        // - FAQ #99 (topik-lama-v1) removed from bundle
        final v2Bundle = <Map<String, Object?>>[
          ...defaultChatbotFaqs,
          {
            'id': 29,
            'slug': 'perawatan-tali-pusat-bayi',
            'category': 'bayi',
            'canonical_question':
                'Bagaimana cara merawat tali pusat bayi baru lahir?',
            'question_variants': [
              'Bagaimana cara merawat tali pusat bayi baru lahir?',
              'Cara membersihkan pusar bayi baru lahir agar cepat kering',
            ],
            'keywords': 'tali pusat, pusar bayi',
            'answer':
                'Jaga tali pusat bayi tetap bersih dan kering tanpa dibubuhi ramuan apa pun ya, Bunda.',
            'is_active': true,
          },
        ];

        PackageInfo.setMockInitialValues(
          appName: 'IbuSehat',
          packageName: 'com.ibusehat.mobile',
          version: '1.1.0',
          buildNumber: '2',
          buildSignature: '',
        );
        ChatbotFaqRepository.instance.bundledFaqsOverride = v2Bundle;
        await ChatbotFaqRepository.instance.ensureSeeded();

        // 1. Previous answer on FAQ #1 was overwritten with the new release bundle!
        final upgradedMenu = await OfflineChatEngine.instance.answer(
          'Contoh menu makanan sehari-hari untuk busui',
        );
        expect(upgradedMenu.reply, contains('Oatmeal dengan potongan pisang'));

        // 2. Newly bundled FAQ #29 in v1.1.0+2 is immediately queryable offline!
        final newFaqAnswer = await OfflineChatEngine.instance.answer(
          'Gimana cara membersihkan pusar bayi baru lahir agar cepat kering?',
        );
        expect(newFaqAnswer.kind, OfflineReplyKind.faqMatch);
        expect(newFaqAnswer.matchedSlug, 'perawatan-tali-pusat-bayi');

        // 3. Removed FAQ #99 from v1.0.0+1 was wiped from SQLite!
        final obsoleteCount = Sqflite.firstIntValue(
              await testDb.rawQuery(
                'SELECT COUNT(*) FROM chatbot_faqs WHERE slug = ?',
                ['topik-lama-v1'],
              ),
            ) ??
            0;
        expect(obsoleteCount, 0);

        // 4. Recorded bundle version in SQLite matches 1.1.0+2.
        final stateRows = await testDb.query(
          'catalog_sync_state',
          where: 'catalog_key = ?',
          whereArgs: [ChatbotFaqRepository.bundleStateKey],
        );
        expect(stateRows.single['server_version'], '1.1.0+2');

        ChatbotRouterService.instance.httpClient = mockClient;
        await ChatbotRouterService.instance.verifyBackendReachable(force: true);
        expect(anyFaqEndpointCalled, isFalse);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: ChatbotPage(enableBackgroundMonitor: false),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump();

      expect(find.text('IbuSehat AI'), findsOneWidget);
      expect(find.text('Didukung oleh Google Gemini'), findsOneWidget);

      isServerOnline = false;
      await tester.runAsync(() async {
        await ChatbotRouterService.instance.verifyBackendReachable(force: true);
      });
      await tester.pump();

      expect(find.text('IbuSehat Chatbot'), findsOneWidget);
      expect(
        find.text('Mode offline · jawaban dari FAQ tersimpan'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Kemampuan terbatas saat offline'),
        findsOneWidget,
      );
      expect(anyFaqEndpointCalled, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    '5. ChatbotPage displays 3-sparkle loading animation only while loading, removes left sparkle gutter on answered AI messages, and keeps user bubbles right-aligned without dead space',
    (tester) async {
      final replyCompleter1 = Completer<http.Response>();
      final replyCompleter2 = Completer<http.Response>();
      int chatCallCount = 0;

      ChatbotRouterService.instance.httpClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/test')) {
          return http.Response(jsonEncode({'status': 'OK'}), 200);
        }
        if (path.endsWith('/gemini/sessions')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        if (path.endsWith('/gemini/chat')) {
          chatCallCount++;
          return chatCallCount == 1
              ? replyCompleter1.future
              : replyCompleter2.future;
        }
        return http.Response('{}', 200);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: ChatbotPage(enableBackgroundMonitor: false),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump();

      // Send a user message and verify sparkle loading appears while waiting.
      await tester.enterText(
        find.byType(TextField),
        'Menu sehat untuk ibu menyusui apa ya?',
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();

      final sparklePaintFinder = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.size == const Size(38, 30),
      );
      expect(sparklePaintFinder, findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);

      // Verify user bubble renders right-aligned without longestLine expansion gap.
      final userTextWidget = tester.widget<Text>(
        find.text('Menu sehat untuk ibu menyusui apa ya?'),
      );
      expect(userTextWidget.textWidthBasis, TextWidthBasis.longestLine);
      expect(userTextWidget.style?.fontFamily, 'Google Sans Flex');
      expect(userTextWidget.style?.fontSize, 17);

      // Complete AI response #1 and verify sparkle loading vanishes while answer + disclaimer appear.
      replyCompleter1.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'reply': 'Bunda bisa konsumsi ikan kembung dan sayur bayam.',
              'session_id': 99,
            },
          }),
          200,
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(sparklePaintFinder, findsNothing);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      expect(
        find.textContaining('AI dapat membuat kesalahan.'),
        findsOneWidget,
      );

      // Send a 2nd user message: disclaimer on answer #1 must disappear while waiting.
      await tester.enterText(
        find.byType(TextField),
        'Berapa gelas air putih per hari?',
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();

      expect(sparklePaintFinder, findsOneWidget);
      expect(
        find.textContaining('AI dapat membuat kesalahan.'),
        findsNothing,
      );

      // Complete AI response #2: disclaimer reappears ONLY once under the latest answer.
      replyCompleter2.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'reply': 'Usahakan minum sekitar 2,5 sampai 3 liter air per hari ya, Bunda.',
              'session_id': 99,
            },
          }),
          200,
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(sparklePaintFinder, findsNothing);
      expect(
        find.textContaining('AI dapat membuat kesalahan.'),
        findsOneWidget,
      );

      // Verify Scaffold keeps content stationary when soft keyboard opens.
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.resizeToAvoidBottomInset, isFalse);

      // Switch to offline mode and send a question: disclaimer must NOT appear for offline FAQ answers.
      ChatbotRouterService.instance.httpClient = MockClient((_) async {
        throw const SocketException('Offline');
      });
      await tester.runAsync(() async {
        await ChatbotRouterService.instance.verifyBackendReachable(force: true);
      });
      await tester.pump();

      await tester.enterText(
        find.byType(TextField),
        'ASI aku sedikit gimana cara memperbanyak ASI?',
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(
        find.textContaining('AI dapat membuat kesalahan.'),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
