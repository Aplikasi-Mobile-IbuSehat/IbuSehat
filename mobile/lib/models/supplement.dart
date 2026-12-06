import 'package:flutter/material.dart';
import 'package:mobile/models/sync_status.dart';

class Supplement {
  final String? logId;
  final String id;
  final String name;
  final String description;
  final TimeOfDay? reminderTime;
  final bool isSystemRecommendation;
  final bool isTaken;

  final String composition;
  final String dosageForm;
  final String packaging;
  final String rules;
  final String source;
  final String? imageUrl;

  final String? localId;
  final int? serverId;
  final SyncStatus syncStatus;
  final DateTime? createdAt;

  Supplement({
    this.logId,
    required this.id,
    required this.name,
    this.description = '',
    this.reminderTime,
    this.isSystemRecommendation = false,
    this.isTaken = false,
    this.composition = '',
    this.dosageForm = '',
    this.packaging = '',
    this.rules = 'Gunakan sesuai anjuran dokter atau petunjuk pada kemasan',
    this.source = '',
    this.imageUrl,
    this.localId,
    this.serverId,
    this.syncStatus = SyncStatus.synced,
    this.createdAt,
  });

  Supplement copyWith({
    String? logId,
    String? id,
    String? name,
    String? description,
    TimeOfDay? reminderTime,
    bool clearReminderTime = false,
    bool? isSystemRecommendation,
    bool? isTaken,
    String? composition,
    String? dosageForm,
    String? packaging,
    String? rules,
    String? source,
    String? imageUrl,
    String? localId,
    int? serverId,
    SyncStatus? syncStatus,
    DateTime? createdAt,
  }) {
    return Supplement(
      logId: logId ?? this.logId,
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      reminderTime:
          clearReminderTime ? null : (reminderTime ?? this.reminderTime),
      isSystemRecommendation:
          isSystemRecommendation ?? this.isSystemRecommendation,
      isTaken: isTaken ?? this.isTaken,
      composition: composition ?? this.composition,
      dosageForm: dosageForm ?? this.dosageForm,
      packaging: packaging ?? this.packaging,
      rules: rules ?? this.rules,
      source: source ?? this.source,
      imageUrl: imageUrl ?? this.imageUrl,
      localId: localId ?? this.localId,
      serverId: serverId ?? this.serverId,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory Supplement.fromJson(
    Map<String, dynamic> json, {
    String? baseUrl,
  }) {
    final rawImage =
        (json['gambar'] ?? json['image_url'] ?? '').toString().trim();
    final resolvedImage = resolveImageUrl(rawImage, baseUrl);

    return Supplement(
      id: (json['id'] ?? '').toString(),
      name: (json['nama_suplemen'] ?? json['name'] ?? '').toString(),
      description: (json['deskripsi'] ?? '').toString(),
      composition: (json['komposisi'] ?? '').toString(),
      dosageForm: (json['bentuk_sediaan'] ?? '').toString(),
      packaging: (json['kemasan'] ?? '').toString(),
      rules: (json['aturan_pakai'] ?? '').toString(),
      source: (json['sumber'] ?? '').toString(),
      imageUrl: resolvedImage,
    );
  }

  factory Supplement.fromCatalogRow(
    Map<String, Object?> row, {
    String? baseUrl,
  }) {
    final rawImage = (row['image_url'] ?? '').toString().trim();
    return Supplement(
      id: (row['id'] ?? '').toString(),
      name: (row['name'] ?? '').toString(),
      composition: (row['composition'] ?? '').toString(),
      dosageForm: (row['dosage_form'] ?? '').toString(),
      packaging: (row['packaging'] ?? '').toString(),
      rules: (row['usage_rule'] ?? '').toString(),
      source: (row['source'] ?? '').toString(),
      imageUrl: resolveImageUrl(rawImage, baseUrl),
    );
  }

  factory Supplement.fromLogJson(
    Map<String, dynamic> json, {
    String? baseUrl,
  }) {
    final rawImage = (json['gambar'] ?? '').toString().trim();
    final resolvedImage = resolveImageUrl(rawImage, baseUrl);
    final reminder = parseReminderTime(json['reminder_time']?.toString());
    final parsedServerId = int.tryParse(json['id']?.toString() ?? '');
    final rawUuid = json['client_uuid']?.toString();

    return Supplement(
      logId: (json['id'] ?? rawUuid ?? '').toString(),
      localId: (rawUuid != null && rawUuid.isNotEmpty) ? rawUuid : null,
      serverId: parsedServerId,
      id: (json['supplement_id'] ?? '').toString(),
      name: (json['nama_suplemen'] ?? '').toString(),
      composition: (json['komposisi'] ?? '').toString(),
      packaging: (json['kemasan'] ?? '').toString(),
      rules: (json['aturan_pakai'] ?? '').toString(),
      source: (json['source'] ?? '').toString(),
      imageUrl: resolvedImage,
      reminderTime: reminder,
      isTaken: json['is_taken'] == true || json['is_taken']?.toString() == '1',
      syncStatus: SyncStatus.synced,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  factory Supplement.fromLocalLogRow(
    Map<String, Object?> row, {
    String? baseUrl,
  }) {
    final localId = (row['local_id'] ?? '').toString();
    final serverId = (row['server_id'] as num?)?.toInt();
    final rawImage = (row['gambar'] ?? '').toString().trim();
    return Supplement(
      logId: serverId?.toString() ?? localId,
      localId: localId,
      serverId: serverId,
      id: (row['supplement_id'] ?? '').toString(),
      name: (row['nama_suplemen'] ?? '').toString(),
      composition: (row['komposisi'] ?? '').toString(),
      packaging: (row['kemasan'] ?? '').toString(),
      rules: (row['aturan_pakai'] ?? '').toString(),
      source: (row['source'] ?? '').toString(),
      imageUrl: resolveImageUrl(rawImage, baseUrl),
      reminderTime: parseReminderTime(row['reminder_time']?.toString()),
      isTaken: (row['is_taken'] as num?)?.toInt() == 1,
      syncStatus: SyncStatus.fromString(row['sync_status'] as String?),
      createdAt: row['created_at'] != null
          ? DateTime.tryParse(row['created_at'].toString())
          : null,
    );
  }

  static TimeOfDay? parseReminderTime(String? value) {
    if (value == null || value.isEmpty) return null;
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  static String? formatReminderTime(TimeOfDay? value) {
    if (value == null) return null;
    final hh = value.hour.toString().padLeft(2, '0');
    final mm = value.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String? resolveImageUrl(String value, String? baseUrl) {
    if (value.isEmpty) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (baseUrl == null || baseUrl.isEmpty) return value;

    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final normalizedValue = value.replaceAll('\\', '/').trim();

    if (normalizedValue.startsWith('/')) {
      return '$normalizedBase$normalizedValue';
    }

    if (normalizedValue.contains('/')) {
      return '$normalizedBase/$normalizedValue';
    }

    return '$normalizedBase/images/suplement/$normalizedValue';
  }
}
