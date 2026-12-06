import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/theme/app_colors.dart';

/// Status penyimpanan sesi di layar selesai latihan.
enum WorkoutSaveState { saving, saved, failed }

/// Satu set yang selesai, untuk "Detail Semua Set".
typedef WorkoutSetDetail = ({int number, String move, String result});

/// Layar selesai latihan ("Latihan Tersimpan!"): ringkasan, estimasi kalori,
/// dan aksi lanjutan. Semua angka berasal dari latihan yang baru saja
/// dikerjakan.
class WorkoutSavedView extends StatefulWidget {
  const WorkoutSavedView({
    super.key,
    required this.exerciseName,
    required this.startedAt,
    required this.durationSeconds,
    required this.activeSeconds,
    required this.volumeKg,
    required this.doneSets,
    required this.moveCount,
    required this.kcal,
    required this.bodyWeightKg,
    required this.saveState,
    required this.saveError,
    required this.onClose,
    required this.onShare,
    required this.onSaveRoutine,
    required this.onShowDetails,
    required this.onGoHome,
    required this.onRetrySave,
    required this.onEditWeight,
  });

  final String exerciseName;
  final DateTime startedAt;
  final int durationSeconds;
  final int activeSeconds;
  final double volumeKg;
  final int doneSets;
  final int moveCount;
  final int kcal;
  final double? bodyWeightKg;
  final WorkoutSaveState saveState;
  final String? saveError;

  final VoidCallback onClose;
  final VoidCallback onShare;
  final VoidCallback onSaveRoutine;
  final VoidCallback onShowDetails;
  final VoidCallback onGoHome;
  final VoidCallback onRetrySave;
  final VoidCallback onEditWeight;

  @override
  State<WorkoutSavedView> createState() => _WorkoutSavedViewState();
}

/// Warna layar selesai (solid, pink & biru langit lembut).
const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;
const _blue = AppPalette.sky;
const _blueSoft = AppPalette.skySoft;
const _lavender = AppPalette.lavender;
const _lavenderSoft = AppPalette.lavenderSoft;
const _amber = AppPalette.amber;
const _amberSoft = AppPalette.amberSoft;

String formatWorkoutDuration(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return m == 0 ? '${s}d' : '${m}m ${s}d';
}

class _WorkoutSavedViewState extends State<WorkoutSavedView> {
  static final _kg = NumberFormat('#,##0.#', 'id');

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final saved = widget.saveState == WorkoutSaveState.saved;
    final weight = widget.bodyWeightKg;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ------------------------------------------------------- header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              _CircleIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Tutup',
                onTap: widget.onClose,
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: _pink,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'IBUSEHAT POSTPARTUM',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: _lavender.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              _CircleIconButton(
                icon: Icons.share_outlined,
                tooltip: 'Bagikan',
                onTap: saved ? widget.onShare : null,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            children: [
              // ---------------------------------------------- hero
              Center(child: _HeroBadge(state: widget.saveState)),
              const SizedBox(height: 16),
              Text(
                switch (widget.saveState) {
                  WorkoutSaveState.saving => 'Menyimpan latihan…',
                  WorkoutSaveState.saved => 'Latihan Tersimpan!',
                  WorkoutSaveState.failed => 'Latihan belum tersimpan',
                },
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                  height: 1.15,
                ),
              ),
              if (widget.saveState == WorkoutSaveState.failed) ...[
                const SizedBox(height: 6),
                Text(
                  widget.saveError ?? 'Periksa koneksi lalu coba lagi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: FilledButton.icon(
                    onPressed: widget.onRetrySave,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text(
                      'Coba simpan lagi',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: _pink,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),

              // ---------------------------------------------- statistik
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: Icons.schedule_rounded,
                      color: _lavender,
                      soft: _lavenderSoft,
                      label: 'DURASI',
                      value: formatWorkoutDuration(widget.durationSeconds),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: widget.volumeKg > 0
                        ? _StatTile(
                            icon: Icons.fitness_center_rounded,
                            color: _pink,
                            soft: _pinkSoft,
                            label: 'BEBAN TOTAL',
                            value: '${_kg.format(widget.volumeKg)} kg',
                          )
                        : _StatTile(
                            icon: Icons.timer_outlined,
                            color: _pink,
                            soft: _pinkSoft,
                            label: 'WAKTU GERAK',
                            value: formatWorkoutDuration(widget.activeSeconds),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: Icons.layers_outlined,
                      color: _blue,
                      soft: _blueSoft,
                      label: 'TOTAL SET',
                      value: '${widget.doneSets} Set',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: Icons.self_improvement_rounded,
                      color: _pink,
                      soft: _pinkSoft,
                      label: 'GERAKAN',
                      value: '${widget.moveCount} Gerakan',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // ---------------------------------------------- kalori
              Container(
                padding: const EdgeInsets.all(16),
                decoration: _card(s),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const _IconTile(
                          icon: Icons.local_fire_department_rounded,
                          color: _amber,
                          soft: _amberSoft,
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ESTIMASI KALORI',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: s.muted,
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '${widget.kcal}',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    color: s.ink,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'kkal',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: s.muted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: s.muted,
                        ),
                        children: [
                          TextSpan(
                            text: weight != null
                                ? 'Dihitung berdasarkan berat badan ${_kg.format(weight)} kg. '
                                : 'Dihitung dengan perkiraan berat badan 60 kg. ',
                          ),
                          const TextSpan(
                            text:
                                'Perbarui berat badan Bunda agar perhitungan kalori lebih akurat. ',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: widget.onEditWeight,
                      child: const Text(
                        'Ubah berat badan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _pink,
                          decoration: TextDecoration.underline,
                          decorationColor: _pink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ------------------------------------------------------- aksi
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          decoration: BoxDecoration(
            color: s.pageBackground,
            border: Border(top: BorderSide(color: s.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: saved ? widget.onShare : null,
                icon: const Icon(Icons.ios_share_rounded, size: 20),
                label: const Text(
                  'Bagikan ke Instagram Story',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _pink,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: _pink.withValues(alpha: 0.35),
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: widget.onSaveRoutine,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text(
                  'Simpan sebagai Jadwal Rutinitas',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _pinkSoft,
                  foregroundColor: _pink,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _OutlineAction(
                      icon: Icons.format_list_bulleted_rounded,
                      label: 'Detail Semua Set',
                      onTap: widget.onShowDetails,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _OutlineAction(
                      icon: Icons.home_outlined,
                      label: 'Ke Beranda',
                      onTap: widget.onGoHome,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  BoxDecoration _card(DashboardStyle s) => BoxDecoration(
    color: s.card,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: s.hairline),
  );
}

/// Ikon besar di atas judul: kotak putih berbingkai pink dengan centang dan
/// bintang kecil; berubah sesuai status simpan.
class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.state});

  final WorkoutSaveState state;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    final Widget icon = switch (state) {
      WorkoutSaveState.saving => const SizedBox(
        width: 30,
        height: 30,
        child: CircularProgressIndicator(strokeWidth: 3, color: _pink),
      ),
      WorkoutSaveState.saved => const Icon(
        Icons.check_rounded,
        color: _pink,
        size: 44,
      ),
      WorkoutSaveState.failed => Icon(
        Icons.cloud_off_rounded,
        color: Colors.red.shade400,
        size: 38,
      ),
    };

    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: s.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _pinkSoft, width: 3),
            ),
            child: icon,
          ),
          if (state == WorkoutSaveState.saved)
            Positioned(
              right: 0,
              top: -4,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: const Color(0xFFD08700),
                  shape: BoxShape.circle,
                  border: Border.all(color: s.pageBackground, width: 2.5),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.color,
    required this.soft,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final Color soft;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: s.hairline),
      ),
      child: Row(
        children: [
          _IconTile(icon: icon, color: color, soft: soft),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: s.muted,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: s.ink,
                    ),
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

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.color,
    required this.soft,
  });

  final IconData icon;
  final Color color;
  final Color soft;
  static const double size = 40;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: s.card,
      shape: CircleBorder(side: BorderSide(color: s.hairline)),
      child: IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon, size: 20, color: s.ink),
        disabledColor: s.faint,
      ),
    );
  }
}

class _OutlineAction extends StatelessWidget {
  const _OutlineAction({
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
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: s.ink,
        backgroundColor: s.card,
        side: BorderSide(color: s.hairline),
        minimumSize: const Size.fromHeight(46),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu story Instagram (9:16) yang dibagikan. Dirender ke gambar
/// 1080×1920 lewat screenshot.
class WorkoutStoryCard extends StatelessWidget {
  const WorkoutStoryCard({
    super.key,
    required this.exerciseName,
    required this.date,
    required this.duration,
    required this.sets,
    required this.kcal,
  });

  final String exerciseName;
  final DateTime date;
  final String duration;
  final int sets;
  final int kcal;

  @override
  Widget build(BuildContext context) {
    Widget stat(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF24202E),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF6E6A7A)),
            ),
          ],
        ),
      ),
    );

    return Container(
      width: 360,
      height: 640,
      color: _pinkSoft,
      padding: const EdgeInsets.fromLTRB(28, 48, 28, 40),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(99),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.favorite_rounded, size: 14, color: _pink),
                SizedBox(width: 6),
                Text(
                  'IbuSehat',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _pink,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: _pink,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 56,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Latihan selesai!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: Color(0xFF24202E),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            exerciseName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _pink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('EEEE, d MMMM yyyy', 'id').format(date),
            style: const TextStyle(fontSize: 13, color: Color(0xFF6E6A7A)),
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              stat(duration, 'Durasi'),
              const SizedBox(width: 10),
              stat('$sets', 'Set'),
              const SizedBox(width: 10),
              stat('$kcal', 'Kkal'),
            ],
          ),
          const Spacer(),
          const Text(
            'Pulih bertahap, sehat bersama 💗',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF24202E),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '#IbuSehat  #PulihBersama',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: _blue,
            ),
          ),
        ],
      ),
    );
  }
}
