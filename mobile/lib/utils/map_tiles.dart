import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Peta dasar OpenStreetMap: open source, gratis, tanpa API key.
/// Kebijakan pemakaian: https://operations.osmfoundation.org/policies/tiles/
const String kOsmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Lapisan peta yang dipakai semua layar aktivitas (tracking, ringkasan,
/// riwayat, detail).
TileLayer osmTileLayer() => TileLayer(
  urlTemplate: kOsmTileUrl,
  userAgentPackageName: 'com.ibusehat.app',
  maxNativeZoom: 19,
);

/// Atribusi wajib OpenStreetMap di pojok peta.
Widget osmAttribution() =>
    const SimpleAttributionWidget(source: Text('OpenStreetMap contributors'));
