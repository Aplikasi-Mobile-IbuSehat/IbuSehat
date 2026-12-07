import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();

  static const String _dbName = 'ibusehat_offline.db';
  static const int _schemaVersion = 3;

  Database? _db;
  Future<Database>? _opening;

  Database? get currentOpenDatabase =>
      (_db != null && _db!.isOpen) ? _db : null;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    return _opening ??= _open().whenComplete(() {
      _opening = null;
    });
  }

  Future<void> initForTest(Database testDb) async {
    await close();
    _db = testDb;
    await createSchema(testDb);
  }

  Future<Database> _open() async {
    // Di web, sqflite biasa tidak tersedia; pakai SQLite WebAssembly
    // (web/sqlite3.wasm dan web/sqflite_sw.js).
    if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;

    final dbDir = await getDatabasesPath();
    final fullPath = p.join(dbDir, _dbName);

    final db = await openDatabase(
      fullPath,
      version: _schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await createSchema(db);
      },
    );
    _db = db;
    return db;
  }

  static Future<void> createSchema(Database db) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE IF NOT EXISTS food_catalog (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        name_lower TEXT NOT NULL,
        category TEXT,
        calories REAL NOT NULL DEFAULT 0,
        protein REAL NOT NULL DEFAULT 0,
        carbohydrate REAL NOT NULL DEFAULT 0,
        fat REAL NOT NULL DEFAULT 0,
        updated_at TEXT
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_food_catalog_name_lower ON food_catalog(name_lower)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_food_catalog_category ON food_catalog(category)',
    );

    batch.execute('''
      CREATE TABLE IF NOT EXISTS supplement_catalog (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        name_lower TEXT NOT NULL,
        composition TEXT,
        dosage_form TEXT,
        packaging TEXT,
        usage_rule TEXT,
        source TEXT,
        image_url TEXT,
        updated_at TEXT
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_supplement_catalog_name_lower ON supplement_catalog(name_lower)',
    );

    batch.execute('''
      CREATE TABLE IF NOT EXISTS food_logs_local (
        local_id TEXT PRIMARY KEY,
        server_id INTEGER UNIQUE,
        user_id INTEGER NOT NULL,
        makanan_id INTEGER,
        nama_makanan TEXT NOT NULL,
        weight REAL NOT NULL,
        kcal REAL NOT NULL,
        protein REAL NOT NULL DEFAULT 0,
        carbs REAL NOT NULL DEFAULT 0,
        fat REAL NOT NULL DEFAULT 0,
        category TEXT,
        log_date TEXT NOT NULL,
        sync_status TEXT NOT NULL,
        pending_action TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_sync_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_food_logs_user_date ON food_logs_local(user_id, log_date, is_deleted)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_food_logs_sync ON food_logs_local(user_id, sync_status)',
    );

    batch.execute('''
      CREATE TABLE IF NOT EXISTS water_intakes_local (
        local_id TEXT PRIMARY KEY,
        server_id INTEGER UNIQUE,
        user_id INTEGER NOT NULL,
        operation TEXT NOT NULL,
        amount_ml INTEGER NOT NULL,
        date TEXT NOT NULL,
        sync_status TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_sync_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_water_user_date ON water_intakes_local(user_id, date)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_water_sync ON water_intakes_local(user_id, sync_status)',
    );

    batch.execute('''
      CREATE TABLE IF NOT EXISTS supplement_logs_local (
        local_id TEXT PRIMARY KEY,
        server_id INTEGER UNIQUE,
        user_id INTEGER NOT NULL,
        supplement_id INTEGER,
        nama_suplemen TEXT NOT NULL,
        komposisi TEXT,
        kemasan TEXT,
        aturan_pakai TEXT,
        gambar TEXT,
        source TEXT,
        reminder_time TEXT,
        is_taken INTEGER NOT NULL DEFAULT 0,
        log_date TEXT NOT NULL,
        sync_status TEXT NOT NULL,
        pending_action TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_sync_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_supp_logs_user ON supplement_logs_local(user_id, is_deleted)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_supp_logs_sync ON supplement_logs_local(user_id, sync_status)',
    );

    batch.execute('''
      CREATE TABLE IF NOT EXISTS catalog_sync_state (
        catalog_key TEXT PRIMARY KEY,
        initial_sync_completed INTEGER NOT NULL DEFAULT 0,
        last_completed_page INTEGER NOT NULL DEFAULT 0,
        server_version TEXT,
        max_updated_at TEXT,
        last_checked_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS user_sync_state (
        user_id INTEGER NOT NULL,
        entity_type TEXT NOT NULL,
        initial_history_completed INTEGER NOT NULL DEFAULT 0,
        last_completed_page INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT,
        PRIMARY KEY (user_id, entity_type)
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS health_profiles_local (
        user_id INTEGER PRIMARY KEY,
        height REAL,
        weight REAL,
        target_weight REAL,
        age INTEGER,
        delivery_date TEXT,
        is_onboarding_done INTEGER NOT NULL DEFAULT 0,
        pending_onboarding INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_sync_error TEXT,
        updated_at TEXT NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_health_profiles_sync ON health_profiles_local(user_id, sync_status)',
    );

    batch.execute('''
      CREATE TABLE IF NOT EXISTS chatbot_faqs (
        id INTEGER PRIMARY KEY,
        slug TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        canonical_question TEXT NOT NULL,
        keywords TEXT,
        answer TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        updated_at TEXT
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_chatbot_faqs_active ON chatbot_faqs(is_active)',
    );

    batch.execute('''
      CREATE TABLE IF NOT EXISTS chatbot_faq_variants (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        faq_id INTEGER NOT NULL,
        question_text TEXT NOT NULL,
        normalized_text TEXT NOT NULL,
        FOREIGN KEY (faq_id) REFERENCES chatbot_faqs(id) ON DELETE CASCADE
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_chatbot_faq_variants_faq_id ON chatbot_faq_variants(faq_id)',
    );

    await batch.commit(noResult: true);
  }

  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
