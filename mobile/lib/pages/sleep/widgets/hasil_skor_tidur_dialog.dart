import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:share_plus/share_plus.dart';

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;
const _blue = AppPalette.sky;
const _blueSoft = AppPalette.skySoft;

String _str(Map<String, dynamic> data, String key, [String fallback = '-']) {
  final value = data[key];
  if (value == null || value.toString().isEmpty) return fallback;
  return value.toString();
}

int _int(Map<String, dynamic> data, String key) =>
    (data[key] as num?)?.toInt() ?? 0;

/// Label kualitas dalam bahasa Indonesia (server mengirim "Good Sleep", dst).
(String, String) _qualityText(String category, int score) {
  final c = category.toLowerCase();
  if (c.contains('good') || (c == '-' && score >= 80)) {
    return ('Tidur Baik', 'Kualitas Tidur Baik');
  }
  if (c.contains('fair') || (c == '-' && score >= 60)) {
    return ('Tidur Cukup', 'Kualitas Cukup Baik');
  }
  if (c.contains('poor') || (c == '-' && score >= 40)) {
    return ('Tidur Kurang', 'Kualitas Kurang Optimal');
  }
  return ('Tidur Buruk', 'Perlu Perhatian Lebih');
}

/// Warna badge dari label status server.
(Color, Color) _badgeColors(String label, DashboardStyle s) {
  final l = label.toLowerCase();
  Color fg;
  Color bg;
  if (l == 'tidak ada') {
    fg = s.muted;
    bg = s.isDark ? s.track : const Color(0xFFF1F2F6);
  } else if (l.contains('sangat baik')) {
    fg = AppPalette.greenDeep;
    bg = AppPalette.greenSoft;
  } else if (l.contains('baik') || l.contains('ringan')) {
    fg = AppPalette.skyStrong;
    bg = _blueSoft;
  } else if (l.contains('cukup') || l.contains('sedang')) {
    fg = AppPalette.amberDeep;
    bg = AppPalette.amberSoft;
  } else {
    fg = AppPalette.roseDeep;
    bg = _pinkSoft;
  }
  if (s.isDark) bg = fg.withValues(alpha: 0.18);
  return (fg, bg);
}

/// Menampilkan layar Hasil Skor Tidur (naik dari bawah) dengan data dari
/// API / hasil hitung.
///
/// [showLihatRiwayatButton] true saat dibuka dari halaman Catat Tidur:
/// tombol utama membuka Riwayat Tidur dan ada tombol "Catat Ulang Jam Tidur".
Future<void> showHasilSkorTidurDialog(
  BuildContext context,
  Map<String, dynamic> data, {
  bool showLihatRiwayatButton = false,
}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, _, _) => HasilSkorTidurCard(
        data: data,
        showLihatRiwayatButton: showLihatRiwayatButton,
      ),
      transitionsBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
        child: child,
      ),
    ),
  );
}

class HasilSkorTidurCard extends StatefulWidget {
  const HasilSkorTidurCard({
    super.key,
    required this.data,
    this.showLihatRiwayatButton = false,
  });

  final Map<String, dynamic> data;
  final bool showLihatRiwayatButton;

  @override
  State<HasilSkorTidurCard> createState() => _HasilSkorTidurCardState();
}

class _HasilSkorTidurCardState extends State<HasilSkorTidurCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring;

  Map<String, dynamic> get _d => widget.data;

  @override
  void initState() {
    super.initState();
    _ring = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final score = _int(_d, 'score');
    final (_, title) = _qualityText(_str(_d, 'category'), score);
    final sleep = _str(_d, 'sleep_time', '');
    final wake = _str(_d, 'wake_time', '');
    final window = sleep.isEmpty || wake.isEmpty ? '' : ' ($sleep–$wake)';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text:
              'Skor pemulihan tidurku semalam $score/100 — $title.\n'
              'Durasi tidur ${_str(_d, 'sleep_duration')}$window, '
              'terbangun ${_int(_d, 'night_wakings')} kali.\n'
              '#IbuSehat',
        ),
      );
    } catch (e) {
      debugPrint('HasilSkorTidur share: $e');
    }
  }

  void _openHistory() {
    final nav = Navigator.of(context);
    nav.pop();
    nav.pushNamed('/riwayat-tidur');
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    _CircleButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      iconSize: 17,
                      tooltip: 'Kembali',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        'Hasil Skor Tidur',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: s.ink,
                        ),
                      ),
                    ),
                    _CircleButton(
                      icon: Icons.share_outlined,
                      tooltip: 'Bagikan',
                      onTap: _share,
                    ),
                  ],
                ),
              ),
              // Satu halaman tanpa gulir: lingkaran skor menyesuaikan sisa
              // tinggi; di layar sangat pendek seluruh isi diperkecil.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // Tinggi isi selain lingkaran skor (kartu skor tanpa
                      // lingkaran, kartu durasi, tiga kotak, dan jaraknya).
                      const fixed = 490.0;
                      final ring = (box.maxHeight - fixed).clamp(96.0, 150.0);
                      final content = Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _scoreCard(s, ring),
                          const SizedBox(height: 12),
                          _durationCard(s),
                          const SizedBox(height: 12),
                          _statRow(s),
                        ],
                      );
                      if (box.maxHeight - fixed >= 96) {
                        return Align(
                          alignment: Alignment.topCenter,
                          child: content,
                        );
                      }
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: SizedBox(width: box.maxWidth, child: content),
                      );
                    },
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(16, 10, 16, bottom + 12),
                decoration: BoxDecoration(
                  color: s.card,
                  border: Border(
                    top: BorderSide(
                      color: s.isDark ? s.hairline : AppPalette.cardBorder,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PrimaryButton(
                      icon: widget.showLihatRiwayatButton
                          ? Icons.history_rounded
                          : Icons.check_rounded,
                      label: widget.showLihatRiwayatButton
                          ? 'Lihat Riwayat'
                          : 'Selesai',
                      onTap: widget.showLihatRiwayatButton
                          ? _openHistory
                          : () => Navigator.of(context).pop(),
                    ),
                    if (widget.showLihatRiwayatButton) ...[
                      const SizedBox(height: 8),
                      _OutlineButton(
                        icon: Icons.edit_calendar_outlined,
                        label: 'Catat Ulang Jam Tidur',
                        // Kembali ke halaman Catat Tidur untuk mengubah jam.
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Kartu skor ───────────────────────────────────────────────

  Widget _scoreCard(DashboardStyle s, double ring) {
    final score = _int(_d, 'score').clamp(0, 100);
    final (pill, title) = _qualityText(_str(_d, 'category'), score);

    return _Card(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: _pink,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Skor Pemulihan Tidur',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: s.ink,
                  ),
                ),
              ),
              _Badge(
                text: 'Tadi Malam',
                fg: s.muted,
                bg: s.isDark ? s.track : const Color(0xFFF1F2F6),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedBuilder(
            animation: _ring,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_ring.value);
              return SizedBox(
                width: ring,
                height: ring,
                child: CustomPaint(
                  painter: _RingPainter(
                    progress: score / 100 * t,
                    color: _pink,
                    track: s.isDark ? s.track : const Color(0xFFF1F2F6),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(score * t).round()}',
                          style: s.figure(ring * 0.3, color: s.ink),
                        ),
                        Text(
                          '/100',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: s.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _Badge(
            text: pill,
            fg: _pink,
            bg: s.isDark ? _pink.withValues(alpha: 0.18) : _pinkSoft,
            dot: _pink,
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: s.ink,
            ),
          ),
        ],
      ),
    );
  }

  // ── Kartu durasi + garis waktu ───────────────────────────────

  Widget _durationCard(DashboardStyle s) {
    final sleep = _str(_d, 'sleep_time', '');
    final wake = _str(_d, 'wake_time', '');
    final hasWindow = sleep.isNotEmpty && wake.isNotEmpty;
    final wakings = _int(_d, 'night_wakings');
    final awake = _int(_d, 'awake_duration');

    // Bagian terjaga di garis waktu (proporsional, minimal 4%).
    double awakeFrac = 0;
    if (hasWindow && wakings > 0) {
      final total = _minutesBetween(sleep, wake);
      awakeFrac = total <= 0
          ? 0.06
          : (awake / total).clamp(0.04, 0.4).toDouble();
    }

    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconTile(icon: Icons.schedule_rounded, color: _blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Durasi Tidur',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: s.ink,
                  ),
                ),
              ),
              _Badge(
                text: 'Target 7–9j',
                fg: AppPalette.skyStrong,
                bg: s.isDark ? _blue.withValues(alpha: 0.18) : _blueSoft,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  _str(_d, 'sleep_duration'),
                  style: s.figure(30, color: s.ink),
                ),
              ),
              if (hasWindow)
                Text(
                  '$sleep — $wake',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: s.muted,
                  ),
                ),
            ],
          ),
          if (hasWindow) ...[
            const SizedBox(height: 12),
            Divider(
              height: 1,
              color: s.isDark ? s.hairline : const Color(0xFFF1EDF2),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _IconTile(icon: Icons.bedtime_outlined, color: _blue, size: 30),
                const SizedBox(width: 8),
                _TimeLabel(label: 'Mulai Tidur', time: sleep),
                Expanded(
                  child: wakings > 0
                      ? Center(child: _WakePill(wakings: wakings))
                      : const SizedBox.shrink(),
                ),
                _TimeLabel(label: 'Bangun', time: wake, alignEnd: true),
                const SizedBox(width: 8),
                _IconTile(
                  icon: Icons.wb_sunny_outlined,
                  color: _pink,
                  size: 30,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Timeline(awakeFraction: awakeFrac),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Malam', style: TextStyle(fontSize: 11.5, color: s.muted)),
                Expanded(
                  child: Text(
                    wakings > 0
                        ? 'Menyusui / Terjaga Singkat'
                        : 'Tidur tanpa interupsi',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: wakings > 0 ? _pink : AppPalette.greenDeep,
                    ),
                  ),
                ),
                Text('Pagi', style: TextStyle(fontSize: 11.5, color: s.muted)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  int _minutesBetween(String from, String to) {
    int parse(String t) {
      final p = t.split(':');
      if (p.length < 2) return 0;
      return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
    }

    var diff = parse(to) - parse(from);
    if (diff <= 0) diff += 24 * 60;
    return diff;
  }

  // ── Tiga kotak statistik ─────────────────────────────────────

  Widget _statRow(DashboardStyle s) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatTile(
              icon: Icons.nightlight_outlined,
              iconColor: _pink,
              label: 'Konsistensi',
              value: '${_int(_d, 'consistency_percent')}%',
              status: _str(_d, 'consistency_label'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatTile(
              icon: Icons.bedtime_outlined,
              iconColor: _blue,
              label: 'Terbangun',
              value: '${_int(_d, 'night_wakings')} kali',
              status: _str(_d, 'night_wakings_label'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatTile(
              icon: Icons.trending_up_rounded,
              iconColor: s.muted,
              label: 'Utang Tidur',
              value: _str(_d, 'sleep_debt'),
              status: _str(_d, 'sleep_debt_label'),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Komponen ──────────────────────────────────────────────────

class _Card extends StatelessWidget {
  const _Card({required this.child, required this.padding});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: s.isDark ? s.hairline : AppPalette.cardBorder,
        ),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 20,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: s.card,
        shape: CircleBorder(
          side: BorderSide(
            color: s.isDark ? s.hairline : AppPalette.cardBorder,
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, size: iconSize, color: s.ink),
          ),
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color, this.size = 38});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: s.isDark ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.52, color: color),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    required this.fg,
    required this.bg,
    this.dot,
  });

  final String text;
  final Color fg;
  final Color bg;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pil di tengah: "Terbangun 1x".
class _WakePill extends StatelessWidget {
  const _WakePill({required this.wakings});

  final int wakings;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: s.isDark ? _pink.withValues(alpha: 0.18) : _pinkSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: _pink,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Terbangun ${wakings}x',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _pink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeLabel extends StatelessWidget {
  const _TimeLabel({
    required this.label,
    required this.time,
    this.alignEnd = false,
  });

  final String label;
  final String time;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11.5, color: s.muted)),
        Text(
          time,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: s.ink,
          ),
        ),
      ],
    );
  }
}

/// Bilah malam → pagi; bagian pink di tengah = waktu terjaga.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.awakeFraction});

  final double awakeFraction;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 8,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final awakeW = w * awakeFraction;
            return Stack(
              children: [
                Container(color: _blue),
                if (awakeW > 0)
                  Positioned(
                    left: (w - awakeW) * 0.6,
                    width: awakeW,
                    top: 0,
                    bottom: 0,
                    child: Container(color: _pink),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.status,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final (fg, bg) = _badgeColors(status, s);
    return _Card(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ikon dan status sebaris; status boleh dua baris ("Sangat / Baik").
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _IconTile(icon: icon, color: iconColor, size: 30),
              const SizedBox(width: 6),
              Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        // Pindah baris per kata, bukan di tengah kata.
                        status.replaceAll(' ', '\n'),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 12, color: s.muted)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: s.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppPalette.buttonGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _pink.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            width: double.infinity,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: s.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _blue.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          width: double.infinity,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppPalette.skyStrong, size: 19),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: AppPalette.skyStrong,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, base);
    if (progress <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      fg,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
