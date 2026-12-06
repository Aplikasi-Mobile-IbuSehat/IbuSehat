import 'package:flutter/material.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:sqflite/sqflite.dart';

class HealthProfileLocal {
  final int userId;
  final double? height;
  final double? weight;
  final double? targetWeight;
  final int? age;
  final String? deliveryDate;
  final bool isOnboardingDone;
  final bool pendingOnboarding;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  const HealthProfileLocal({
    required this.userId,
    this.height,
    this.weight,
    this.targetWeight,
    this.age,
    this.deliveryDate,
    this.isOnboardingDone = false,
    this.pendingOnboarding = false,
    this.syncStatus = SyncStatus.synced,
    required this.updatedAt,
  });

  bool get isComplete {
    bool inRange(num? v, num min, num max) => v != null && v >= min && v <= max;
    return inRange(height, 100, 220) &&
        inRange(weight, 30, 200) &&
        inRange(targetWeight, 30, 200) &&
        inRange(age, 12, 80) &&
        deliveryDate != null &&
        DateTime.tryParse(deliveryDate!) != null;
  }

  bool get hasAnyHealthField =>
      height != null ||
      weight != null ||
      targetWeight != null ||
      age != null ||
      (deliveryDate != null && deliveryDate!.isNotEmpty);

  Map<String, dynamic> toMap() => {
        'height': height,
        'weight': weight,
        'target_weight': targetWeight,
        'age': age,
        'delivery_date': deliveryDate,
        'is_onboarding_done': isOnboardingDone,
        'health_data_complete': isComplete,
      };

  factory HealthProfileLocal.fromRow(Map<String, Object?> row) {
    return HealthProfileLocal(
      userId: (row['user_id'] as num).toInt(),
      height: (row['height'] as num?)?.toDouble(),
      weight: (row['weight'] as num?)?.toDouble(),
      targetWeight: (row['target_weight'] as num?)?.toDouble(),
      age: (row['age'] as num?)?.toInt(),
      deliveryDate: row['delivery_date']?.toString(),
      isOnboardingDone: (row['is_onboarding_done'] as num?)?.toInt() == 1,
      pendingOnboarding: (row['pending_onboarding'] as num?)?.toInt() == 1,
      syncStatus: SyncStatus.fromString(row['sync_status']?.toString()),
      updatedAt: DateTime.tryParse(row['updated_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class HealthProfileRepository {
  HealthProfileRepository._();

  static final HealthProfileRepository instance = HealthProfileRepository._();

  final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  void notifyChanged() => changeNotifier.value++;

  Future<HealthProfileLocal?> getProfile(int userId) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'health_profiles_local',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return HealthProfileLocal.fromRow(rows.first);
  }

  /// Menyimpan perubahan data kesehatan ke SQLite terlebih dahulu (offline-first).
  Future<HealthProfileLocal> saveLocalProfile({
    required int userId,
    double? height,
    double? weight,
    double? targetWeight,
    int? age,
    String? deliveryDate,
    bool markOnboardingDone = false,
  }) async {
    final db = await LocalDatabase.instance.database;
    final existing = await getProfile(userId);
    final nowIso = DateTime.now().toIso8601String();

    final nextHeight = height ?? existing?.height;
    final nextWeight = weight ?? existing?.weight;
    final nextTargetWeight = targetWeight ?? existing?.targetWeight;
    final nextAge = age ?? existing?.age;
    final nextDeliveryDate = deliveryDate ?? existing?.deliveryDate;
    final nextOnboardingDone =
        markOnboardingDone || (existing?.isOnboardingDone ?? false);
    final nextPendingOnboarding =
        markOnboardingDone || (existing?.pendingOnboarding ?? false);

    final row = <String, Object?>{
      'user_id': userId,
      'height': nextHeight,
      'weight': nextWeight,
      'target_weight': nextTargetWeight,
      'age': nextAge,
      'delivery_date': nextDeliveryDate,
      'is_onboarding_done': nextOnboardingDone ? 1 : 0,
      'pending_onboarding': nextPendingOnboarding ? 1 : 0,
      'sync_status': SyncStatus.pending.value,
      'retry_count': 0,
      'last_sync_error': null,
      'updated_at': nowIso,
    };

    await db.insert(
      'health_profiles_local',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    final saved = HealthProfileLocal.fromRow(row);
    ApiCacheManager.instance.set('user_health_profile', saved.toMap());
    ApiCacheManager.instance.invalidate('progress_summary');
    notifyChanged();
    return saved;
  }

  /// Memperbarui SQLite dari respons server hanya bila tidak ada perubahan lokal yang belum tersinkronisasi.
  Future<HealthProfileLocal?> upsertFromServer(
    int userId,
    Map<String, dynamic> data,
  ) async {
    final db = await LocalDatabase.instance.database;
    final existingRows = await db.query(
      'health_profiles_local',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    if (existingRows.isNotEmpty) {
      final status = existingRows.first['sync_status']?.toString();
      if (status != SyncStatus.synced.value) {
        return HealthProfileLocal.fromRow(existingRows.first);
      }
    }

    double? parseDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
    int? parseInt(dynamic v) =>
        v is int ? v : (v is num ? v.toInt() : int.tryParse(v?.toString() ?? ''));

    final rawDate = data['delivery_date']?.toString();
    final normalizedDate = (rawDate != null && rawDate.length >= 10)
        ? rawDate.substring(0, 10)
        : rawDate;

    final existing =
        existingRows.isNotEmpty ? HealthProfileLocal.fromRow(existingRows.first) : null;

    final height = data.containsKey('height')
        ? parseDouble(data['height'])
        : existing?.height;
    final weight = data.containsKey('weight')
        ? parseDouble(data['weight'])
        : existing?.weight;
    final targetWeight = data.containsKey('target_weight')
        ? parseDouble(data['target_weight'])
        : existing?.targetWeight;
    final age =
        data.containsKey('age') ? parseInt(data['age']) : existing?.age;
    final deliveryDate = data.containsKey('delivery_date')
        ? normalizedDate
        : existing?.deliveryDate;
    final onboardingDone = data['is_onboarding_done'] == true ||
        (existing?.isOnboardingDone ?? false);

    // Jangan membuat baris kosong bila server belum mengirim field kesehatan apa pun.
    if (height == null &&
        weight == null &&
        targetWeight == null &&
        age == null &&
        (deliveryDate == null || deliveryDate.isEmpty) &&
        existing == null) {
      return null;
    }

    final row = <String, Object?>{
      'user_id': userId,
      'height': height,
      'weight': weight,
      'target_weight': targetWeight,
      'age': age,
      'delivery_date': deliveryDate,
      'is_onboarding_done': onboardingDone ? 1 : 0,
      'pending_onboarding': 0,
      'sync_status': SyncStatus.synced.value,
      'retry_count': 0,
      'last_sync_error': null,
      'updated_at': DateTime.now().toIso8601String(),
    };

    await db.insert(
      'health_profiles_local',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    final synced = HealthProfileLocal.fromRow(row);
    if (synced.hasAnyHealthField) {
      ApiCacheManager.instance.set('user_health_profile', synced.toMap());
    }
    notifyChanged();
    return synced;
  }
}
