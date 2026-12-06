import 'package:flutter/material.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';

/// Kartu ringkas satu angka (Langkah, Tidur) di halaman Progress: ikon dalam
/// lingkaran lembut, angka besar, keterangan, lalu bilah progres atau label.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.caption,
    this.unit,
    this.smallLetters = false,
    this.progress,
    this.badge,
    this.loading = false,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String value;

  /// Bila true, huruf di [value] (mis. "j" dan "m" pada "7j 20m") tampil
  /// lebih kecil dari angkanya.
  final bool smallLetters;
  final String? unit;
  final String caption;

  /// Bilah progres 0–1 di bawah keterangan; null = tidak ditampilkan.
  final double? progress;

  /// Label kecil di bawah keterangan, mis. "Kualitas Baik".
  final Widget? badge;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return Material(
      color: s.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: s.isDark ? s.hairline : const Color(0xFFF2E6EC),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: s.isDark ? 0.22 : 0.13),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 19, color: color),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(Icons.chevron_right_rounded, color: s.muted, size: 20),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 32,
                child: loading
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: color,
                          ),
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            _valueText(s),
                            if (unit != null) ...[
                              const SizedBox(width: 4),
                              Text(
                                unit!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: s.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 4),
              Text(
                caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: s.muted,
                ),
              ),
              if (progress != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress!.clamp(0.0, 1.0),
                    minHeight: 5,
                    color: color,
                    backgroundColor: s.isDark
                        ? s.track
                        : const Color(0xFFEFEDF3),
                  ),
                ),
              ],
              if (badge != null) ...[const SizedBox(height: 6), badge!],
            ],
          ),
        ),
      ),
    );
  }

  Widget _valueText(DashboardStyle s) {
    if (!smallLetters) return Text(value, style: s.figure(28));
    final big = s.figure(28);
    final small = s.figure(17);
    return Text.rich(
      TextSpan(
        children: [
          for (final m in RegExp(r'\d+|\D+').allMatches(value))
            TextSpan(
              text: m[0],
              style: RegExp(r'\d').hasMatch(m[0]!) ? big : small,
            ),
        ],
      ),
    );
  }
}
