import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/pages/chatbot/chatbot_page.dart';
import 'package:mobile/pages/diet/add_food_page.dart';
import 'package:mobile/pages/diet/add_supplement_page.dart';
import 'package:mobile/pages/settings/bmi_calculator/bmi_calculator_page.dart';
import 'package:mobile/repositories/catalog_repository.dart';
import 'package:mobile/theme/app_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Database testDb;

  setUp(() async {
    testDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await LocalDatabase.instance.initForTest(testDb);
  });

  tearDown(() async {
    await LocalDatabase.instance.close();
  });

  Future<void> pumpSqflite(WidgetTester tester, {int ticks = 6}) async {
    for (var i = 0; i < ticks; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      });
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  testWidgets(
    'AddFoodPage and AddSupplementPage auto-download and display all catalog items immediately without search query',
    (tester) async {
      CatalogRepository.instance.httpClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/catalog/version')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'foods': {
                  'count': 3,
                  'max_id': 3,
                  'max_updated_at': '2026-12-01 10:00:00',
                  'version': 'v1',
                },
                'supplements': {
                  'count': 2,
                  'max_id': 2,
                  'max_updated_at': '2026-12-01 10:00:00',
                  'version': 's1',
                },
              },
            }),
            200,
          );
        }
        if (path.endsWith('/foods')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 1,
                  'nama_makanan': 'Apel Fuji',
                  'kategori': 'Buah',
                  'kalori_kkal': 52,
                  'protein_g': 0.3,
                  'karbo_g': 13.8,
                  'lemak_g': 0.2,
                  'updated_at': '2026-12-01 10:00:00',
                },
                {
                  'id': 2,
                  'nama_makanan': 'Bayam Bening',
                  'kategori': 'Sayuran',
                  'kalori_kkal': 36,
                  'protein_g': 2.9,
                  'karbo_g': 3.6,
                  'lemak_g': 0.4,
                  'updated_at': '2026-12-01 10:00:00',
                },
                {
                  'id': 3,
                  'nama_makanan': 'Nasi Merah',
                  'kategori': 'Karbohidrat',
                  'kalori_kkal': 216,
                  'protein_g': 5.0,
                  'karbo_g': 44.8,
                  'lemak_g': 1.8,
                  'updated_at': '2026-12-01 10:00:00',
                },
              ],
              'meta': {
                'current_page': 1,
                'last_page': 1,
                'per_page': 100,
                'total': 3,
                'catalog_version': 'v1',
                'max_updated_at': '2026-12-01 10:00:00',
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
                  'komposisi': 'Folic Acid',
                  'kemasan': '30 tablet',
                  'aturan_pakai': '1x sehari',
                  'sumber': 'Halodoc',
                  'gambar': null,
                  'updated_at': '2026-12-01 10:00:00',
                },
                {
                  'id': 11,
                  'nama_suplemen': 'Kalsium Laktat',
                  'komposisi': 'Calcium Lactate 500 mg',
                  'kemasan': '60 tablet',
                  'aturan_pakai': '1x sehari',
                  'sumber': 'Halodoc',
                  'gambar': null,
                  'updated_at': '2026-12-01 10:00:00',
                },
              ],
              'meta': {
                'current_page': 1,
                'last_page': 1,
                'per_page': 100,
                'total': 2,
                'catalog_version': 's1',
                'max_updated_at': '2026-12-01 10:00:00',
              },
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      await tester.pumpWidget(const MaterialApp(home: AddFoodPage()));
      await pumpSqflite(tester);

      // All foods appear immediately without typing any query
      expect(find.text('Apel Fuji'), findsOneWidget);
      expect(find.text('Bayam Bening'), findsOneWidget);
      expect(find.text('Nasi Merah'), findsOneWidget);

      // Filter by typing, then clear to restore full list
      await tester.enterText(find.byType(TextField), 'Bayam');
      await tester.pump(const Duration(milliseconds: 120));
      await pumpSqflite(tester);
      expect(find.text('Bayam Bening'), findsOneWidget);
      expect(find.text('Apel Fuji'), findsNothing);

      await tester.enterText(find.byType(TextField), '');
      await pumpSqflite(tester);
      expect(find.text('Apel Fuji'), findsOneWidget);
      expect(find.text('Nasi Merah'), findsOneWidget);

      // Supplements page also shows all items immediately
      await tester.pumpWidget(const MaterialApp(home: AddSupplementPage()));
      await pumpSqflite(tester);
      expect(find.text('Asam Folat 400 mcg'), findsOneWidget);
      expect(find.text('Kalsium Laktat'), findsOneWidget);

      // Flush any trailing background sync before tearDown closes SQLite
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpSqflite(tester, ticks: 3);
    },
  );

  testWidgets(
    'BMICalculatorPage handles independent inputs, rounding boundaries, WHtR < 0.40, Body Fat classification, and reset on clear',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: BMICalculatorPage()));

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(4));

      // 1. BMI calculates from Weight & Height alone (without Age), and rounds 24.96 -> 25.0 (Kelebihan)
      // 63.9 kg / (1.60 m)^2 = 24.9609375 -> rounds to 25.0 -> must be Kelebihan Berat Badan
      await tester.enterText(fields.at(0), '63.9');
      await tester.enterText(fields.at(1), '160');
      await tester.pump();

      expect(find.text('25.0'), findsOneWidget);
      expect(find.text('Kelebihan Berat Badan'), findsOneWidget);

      // 2. Add Age -> Body Fat % calculates & classifies
      await tester.enterText(fields.at(2), '28');
      await tester.pump();
      expect(find.text('Normal (Cukup)'), findsOneWidget);

      // 3. WHtR < 0.40 is classified as Terlalu Ramping (Kurang), NOT Sehat
      await tester.enterText(fields.at(3), '60'); // 60 / 160 = 0.375 -> 0.38
      await tester.pump();
      expect(find.text('0.38'), findsOneWidget);
      expect(find.text('Terlalu Ramping (Kurang)'), findsOneWidget);

      // 4. WHtR 0.45 -> Risiko Rendah (Sehat)
      await tester.enterText(fields.at(3), '72'); // 72 / 160 = 0.45
      await tester.pump();
      expect(find.text('0.45'), findsOneWidget);
      expect(find.text('Risiko Rendah (Sehat)'), findsOneWidget);

      // 5. Clearing Weight resets BMI & Body Fat while keeping WHtR (waist + height)
      await tester.enterText(fields.at(0), '');
      await tester.pump();
      expect(find.text('Isi berat & tinggi untuk melihat hasil'), findsOneWidget);
      expect(find.text('0.45'), findsOneWidget);
    },
  );

  testWidgets(
    'AppTheme uses Roboto globally while ChatbotPage preserves Google Sans Flex',
    (tester) async {
      expect(AppTheme.light.textTheme.bodyMedium?.fontFamily, 'Roboto');
      expect(AppTheme.dark.textTheme.bodyMedium?.fontFamily, 'Roboto');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const ChatbotPage(enableBackgroundMonitor: false),
        ),
      );
      await tester.pump();

      final welcomeText = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText() == 'Halo, Ibu!',
        ),
      );
      expect(welcomeText.text.style?.fontFamily, 'Google Sans Flex');
    },
  );
}
