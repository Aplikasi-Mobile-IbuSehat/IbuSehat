import 'package:flutter/material.dart';

/// Status sinyal GPS di bilah atas panel tracking.
enum GpsSignal {
  /// Masih mencari lokasi.
  searching,

  /// Lokasi didapat tapi akurasinya rendah.
  weak,

  /// Lokasi akurat, siap dipakai.
  good,

  /// Izin / GPS bermasalah; bilah bisa diketuk untuk mencoba lagi.
  error,
}

/// Panel statistik gelap: bilah status GPS + kolom angka (waktu, jarak, …).
class StatsPanel extends StatelessWidget {
  const StatsPanel({
    super.key,
    required this.signal,
    required this.signalText,
    required this.stats,
    this.onSignalTap,
  });

  final GpsSignal signal;
  final String signalText;

  /// Pasangan (nilai, label), mis. ('00:12', 'Waktu').
  final List<(String, String)> stats;

  /// Dipanggil saat bilah status diketuk (mis. coba lagi / buka pengaturan).
  final VoidCallback? onSignalTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (signal) {
      GpsSignal.good => (
        const Color(0xFF14532D),
        const Color(0xFF4ADE80),
        Icons.gps_fixed,
      ),
      GpsSignal.weak => (
        const Color(0xFF422006),
        const Color(0xFFE0A100),
        Icons.gps_not_fixed,
      ),
      GpsSignal.searching => (
        const Color(0xFF422006),
        const Color(0xFFE0A100),
        Icons.gps_not_fixed,
      ),
      GpsSignal.error => (
        const Color(0xFF450A0A),
        const Color(0xFFF87171),
        Icons.location_off_rounded,
      ),
    };

    final strip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (signal == GpsSignal.searching)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          else
            Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              signalText,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
          ),
          if (onSignalTap != null) ...[
            const SizedBox(width: 6),
            Icon(Icons.refresh_rounded, size: 18, color: fg),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onSignalTap == null)
          strip
        else
          GestureDetector(onTap: onSignalTap, child: strip),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final (value, label) in stats)
              _StatColumn(value: value, label: label),
          ],
        ),
      ],
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.55),
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
