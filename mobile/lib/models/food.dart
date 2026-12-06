import 'package:flutter/material.dart';
import 'package:mobile/models/sync_status.dart';

class Food {
  final String id;
  final String name;
  final double weight; // in grams (default 100g per serving)
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  final String? category;
  final IconData? icon;
  final Color? color;

  final String? localId;
  final int? serverId;
  final int? catalogId;
  final SyncStatus syncStatus;
  final DateTime? createdAt;

  Food({
    required this.id,
    required this.name,
    required this.weight,
    required this.kcal,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.category,
    this.icon,
    this.color,
    this.localId,
    this.serverId,
    this.catalogId,
    this.syncStatus = SyncStatus.synced,
    this.createdAt,
  });

  Food copyWith({
    String? id,
    String? name,
    double? weight,
    double? kcal,
    double? protein,
    double? carbs,
    double? fat,
    String? category,
    IconData? icon,
    Color? color,
    String? localId,
    int? serverId,
    int? catalogId,
    SyncStatus? syncStatus,
    DateTime? createdAt,
  }) {
    return Food(
      id: id ?? this.id,
      name: name ?? this.name,
      weight: weight ?? this.weight,
      kcal: kcal ?? this.kcal,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      category: category ?? this.category,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      localId: localId ?? this.localId,
      serverId: serverId ?? this.serverId,
      catalogId: catalogId ?? this.catalogId,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory Food.fromJson(Map<String, dynamic> json) {
    final rawId = json['id']?.toString() ?? '';
    return Food(
      id: rawId,
      catalogId: int.tryParse(rawId),
      name: (json['nama_makanan'] ?? json['name'] ?? '').toString(),
      weight: 100.0,
      kcal: double.tryParse(json['kalori_kkal']?.toString() ?? '') ?? 0,
      protein: double.tryParse(json['protein_g']?.toString() ?? '') ?? 0,
      carbs: double.tryParse(json['karbo_g']?.toString() ?? '') ?? 0,
      fat: double.tryParse(json['lemak_g']?.toString() ?? '') ?? 0,
      category: json['kategori'] as String?,
    );
  }

  factory Food.fromCatalogRow(Map<String, Object?> row) {
    final catalogId = (row['id'] as num).toInt();
    return Food(
      id: catalogId.toString(),
      catalogId: catalogId,
      name: (row['name'] ?? '').toString(),
      weight: 100.0,
      kcal: (row['calories'] as num?)?.toDouble() ?? 0,
      protein: (row['protein'] as num?)?.toDouble() ?? 0,
      carbs: (row['carbohydrate'] as num?)?.toDouble() ?? 0,
      fat: (row['fat'] as num?)?.toDouble() ?? 0,
      category: row['category'] as String?,
    );
  }

  factory Food.fromLogJson(Map<String, dynamic> json) {
    final parsedServerId = int.tryParse(json['id']?.toString() ?? '');
    final parsedCatalogId = json['makanan_id'] != null
        ? int.tryParse(json['makanan_id'].toString())
        : null;
    final rawUuid = json['client_uuid']?.toString();
    return Food(
      id: (json['id'] ?? rawUuid ?? '').toString(),
      localId: (rawUuid != null && rawUuid.isNotEmpty) ? rawUuid : null,
      serverId: parsedServerId,
      catalogId: parsedCatalogId,
      name: (json['nama_makanan'] ?? '').toString(),
      weight: double.tryParse(json['weight']?.toString() ?? '') ?? 0,
      kcal: double.tryParse(json['kcal']?.toString() ?? '') ?? 0,
      protein: double.tryParse(json['protein']?.toString() ?? '') ?? 0,
      carbs: double.tryParse(json['carbs']?.toString() ?? '') ?? 0,
      fat: double.tryParse(json['fat']?.toString() ?? '') ?? 0,
      category: json['category'] as String?,
      syncStatus: SyncStatus.synced,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  factory Food.fromLocalLogRow(Map<String, Object?> row) {
    final localId = (row['local_id'] ?? '').toString();
    final serverId = (row['server_id'] as num?)?.toInt();
    final catalogId = (row['makanan_id'] as num?)?.toInt();
    return Food(
      id: serverId?.toString() ?? localId,
      localId: localId,
      serverId: serverId,
      catalogId: catalogId,
      name: (row['nama_makanan'] ?? '').toString(),
      weight: (row['weight'] as num?)?.toDouble() ?? 0,
      kcal: (row['kcal'] as num?)?.toDouble() ?? 0,
      protein: (row['protein'] as num?)?.toDouble() ?? 0,
      carbs: (row['carbs'] as num?)?.toDouble() ?? 0,
      fat: (row['fat'] as num?)?.toDouble() ?? 0,
      category: row['category'] as String?,
      syncStatus: SyncStatus.fromString(row['sync_status'] as String?),
      createdAt: row['created_at'] != null
          ? DateTime.tryParse(row['created_at'].toString())
          : null,
    );
  }
}
