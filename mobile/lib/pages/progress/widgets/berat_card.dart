import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/settings/edit_health_data_page.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/widgets/update_weight_sheet.dart';
import 'package:mobile/theme/app_colors.dart';

/// Berat badan saat ini vs target, dari Data Kesehatan pengguna.
class BeratCard extends StatefulWidget {
  const BeratCard({super.key});

  @override
  State<BeratCard> createState() => _BeratCardState();
}

const _green = AppPalette.greenDeep;
const _greenSoft = AppPalette.greenSoft;
const _accent = AppPalette.rose;

class _BeratCardState extends State<BeratCard> {
  static final _kg = NumberFormat('#,##0.#', 'id');

  double? _weight;
  double? _target;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
    // Muat ulang saat berat badan diperbarui dari tempat lain (mis. tombol +
    // di Beranda).
    AuthService.instance.profileRevision.addListener(_onProfileChanged);
  }

  @override
  void dispose() {
    AuthService.instance.profileRevision.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onProfileChanged() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await AuthService.instance.fetchProfile();
      if (!mounted) return;
      setState(() {
        _weight = (data['weight'] as num?)?.toDouble();
        _target = (data['target_weight'] as num?)?.toDouble();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// Ketuk kartu / "Ubah": pop-up perbarui berat badan. Bila target belum
  /// diisi, buka Data Kesehatan lengkap (pop-up hanya mengubah berat).
  Future<void> _edit() async {
    if (_target == null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const EditHealthDataPage()),
      );
      if (mounted) _load();
      return;
    }
    // Kartu memuat ulang sendiri lewat profileRevision setelah tersimpan.
    await showUpdateWeightSheet(context);
  }

  static final _oneDecimal = NumberFormat('0.0', 'id');

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final weight = _weight;
    final target = _target;
    final hasData = !_loading && !_failed && weight != null && target != null;

    // "Target: 50,0 kg (+0,1 kg)" — selisih berat sekarang terhadap target
    // ditulis pink.
    String? subtitle;
    String? deltaText;
    if (target != null) {
      subtitle = 'Target: ${_oneDecimal.format(target)} kg';
      if (weight != null) {
        final delta = weight - target;
        final sign = delta > 0 ? '+' : (delta < 0 ? '−' : '±');
        deltaText = ' ($sign${_oneDecimal.format(delta.abs())} kg)';
      }
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _accent.withValues(alpha: 0.06),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Material(
        color: s.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
            color: s.isDark ? s.hairline : const Color(0xFFF2E1E8),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _loading ? null : _edit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: DashboardStyle.rose.withValues(
                          alpha: s.isDark ? 0.22 : 0.14,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.scale_outlined,
                        size: 22,
                        color: _accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Berat Badan',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: s.ink,
                            ),
                          ),
                          if (subtitle != null)
                            Text.rich(
                              TextSpan(
                                text: subtitle,
                                children: [
                                  if (deltaText != null)
                                    TextSpan(
                                      text: deltaText,
                                      style: const TextStyle(
                                        color: _accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: s.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: [
                          BoxShadow(
                            color: DashboardStyle.rose.withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: AppPalette.rose,
                        shape: const StadiumBorder(),
                        child: InkWell(
                          onTap: _loading ? null : _edit,
                          customBorder: const StadiumBorder(),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 15,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Ubah',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (hasData) _body(s, weight, target) else _placeholder(s),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder(DashboardStyle s) {
    if (_loading) {
      return const SizedBox(
        height: 96,
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: DashboardStyle.rose,
            ),
          ),
        ),
      );
    }
    if (_failed) {
      return Row(
        children: [
          Expanded(
            child: Text(
              'Data berat belum bisa dimuat.',
              style: TextStyle(fontSize: 13, height: 1.4, color: s.muted),
            ),
          ),
          TextButton(
            onPressed: _load,
            style: TextButton.styleFrom(foregroundColor: DashboardStyle.rose),
            child: const Text(
              'Coba lagi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    }
    return Text(
      'Isi berat dan target berat di Data Kesehatan untuk melihat progresmu di sini.',
      style: TextStyle(fontSize: 13, height: 1.4, color: s.muted),
    );
  }

  Widget _body(DashboardStyle s, double weight, double target) {
    final diff = (weight - target).abs();
    final reached = diff < 0.5;
    final near = diff <= 2;
    // Kedekatan ke target: rasio berat lebih kecil terhadap yang lebih besar.
    final ratio = (weight < target ? weight / target : target / weight).clamp(
      0.0,
      1.0,
    );
    final percent = reached ? 100 : (ratio * 100).floor();
    final direction = weight > target ? 'turun' : 'naik';

    final (statusText, statusColor, statusBg) = reached
        ? ('Sudah di target berat badan', _green, _greenSoft)
        : near
        ? ('Dekat target berat badan', _green, _greenSoft)
        : (
            '${_kg.format(diff)} kg lagi ($direction) menuju target',
            DashboardStyle.rose,
            const Color(0xFFFFE6EF),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'BERAT SEKARANG',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: s.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(_kg.format(weight), style: s.figure(30)),
                      const SizedBox(width: 4),
                      Text(
                        'kg',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: s.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'TARGET CAPAIAN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: s.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Text('$percent%', style: s.figure(26, color: _accent)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 9,
            color: _accent,
            backgroundColor: s.isDark ? s.track : const Color(0xFFF2EEF6),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: s.isDark ? statusColor.withValues(alpha: 0.2) : statusBg,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                reached || near
                    ? Icons.check_circle_outline_rounded
                    : Icons.flag_outlined,
                size: 16,
                color: statusColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
