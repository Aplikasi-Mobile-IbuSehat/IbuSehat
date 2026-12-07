import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/widgets/app_action_button.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/widgets/shimmer_skeleton.dart';

/// Pop-up untuk memperbarui berat badan saat ini dengan pemilih roda
/// (wheel picker) seperti pengatur waktu tidur. Nilai yang tersimpan
/// langsung dipakai kartu Berat di halaman Progres.
Future<void> showUpdateWeightSheet(BuildContext context) async {
  final message = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _UpdateWeightSheet(),
  );
  if (message != null && context.mounted) CustomToast.show(context, message);
}

class _UpdateWeightSheet extends StatefulWidget {
  const _UpdateWeightSheet();

  @override
  State<_UpdateWeightSheet> createState() => _UpdateWeightSheetState();
}

class _UpdateWeightSheetState extends State<_UpdateWeightSheet> {
  static const int _minKg = 30;
  static const int _maxKg = 200;
  static final _kg = NumberFormat('#,##0.#', 'id');

  late final FixedExtentScrollController _intController;
  late final FixedExtentScrollController _decController;

  int _whole = 60; // bagian bulat (kg)
  int _tenth = 0; // sepersepuluh (0-9)
  double? _previous;
  double? _target;
  bool _loading = true;
  bool _saving = false;
  bool _touched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Isi langsung dari cache memori (sinkron) agar roda tampil seketika.
    final cached = ApiCacheManager.instance.getCachedSync('user_health_profile');
    if (cached is Map) {
      _apply(cached['weight'], cached['target_weight']);
      _loading = _previous == null;
    }
    _intController = FixedExtentScrollController(initialItem: _whole - _minKg);
    _decController = FixedExtentScrollController(initialItem: _tenth);
    _load();
  }

  @override
  void dispose() {
    _intController.dispose();
    _decController.dispose();
    super.dispose();
  }

  void _apply(Object? weight, Object? target) {
    final w = (weight as num?)?.toDouble();
    _previous = w;
    _target = (target as num?)?.toDouble();
    if (w != null) {
      final tenths = (w.clamp(_minKg.toDouble(), _maxKg.toDouble()) * 10).round();
      _whole = tenths ~/ 10;
      _tenth = tenths % 10;
    }
  }

  Future<void> _load() async {
    try {
      final data = await AuthService.instance.fetchProfile();
      if (!mounted) return;
      setState(() {
        final beforeWhole = _whole;
        final beforeTenth = _tenth;
        _apply(data['weight'], data['target_weight']);
        _loading = false;
        // Jangan menggeser roda bila Bunda sudah mulai memilih.
        if (_touched) {
          _whole = beforeWhole;
          _tenth = beforeTenth;
        } else {
          _jumpWheels();
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _jumpWheels() {
    if (_intController.hasClients) _intController.jumpToItem(_whole - _minKg);
    if (_decController.hasClients) _decController.jumpToItem(_tenth);
  }

  double get _value => _whole + _tenth / 10;

  Future<void> _save() async {
    final v = _value;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await AuthService.instance.updateWeight(
        (v * 10).roundToDouble() / 10,
      );
      if (!mounted) return;
      final prev = _previous;
      final change = prev == null || (saved - prev).abs() < 0.05
          ? ''
          : saved < prev
          ? ' (turun ${_kg.format(prev - saved)} kg)'
          : ' (naik ${_kg.format(saved - prev)} kg)';
      Navigator.pop(
        context,
        'Berat badan diperbarui: ${_kg.format(saved)} kg$change',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Widget _wheel({
    required DashboardStyle s,
    required FixedExtentScrollController controller,
    required int count,
    required int selected,
    required int Function(int index) labelOf,
    required ValueChanged<int> onChanged,
    required double width,
    bool padTwo = false,
  }) {
    return SizedBox(
      width: width,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: 48,
        perspective: 0.004,
        diameterRatio: 1.4,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (i) {
          HapticFeedback.selectionClick();
          onChanged(i);
        },
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: count,
          builder: (context, i) {
            final isSelected = selected == i;
            final text = labelOf(i).toString();
            return Center(
              child: Text(
                padTwo ? text.padLeft(2, '0') : text,
                style: TextStyle(
                  fontSize: isSelected ? 30 : 22,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w400,
                  color: isSelected ? DashboardStyle.rose : s.faint,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    final info = [
      if (_previous != null) 'Terakhir ${_kg.format(_previous)} kg',
      if (_target != null) 'Target ${_kg.format(_target)} kg',
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: s.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: Text(
                        'Batal',
                        style: TextStyle(
                          color: s.muted,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Berat Badan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: s.ink,
                        ),
                      ),
                    ),
                    // Penyeimbang agar judul tetap di tengah.
                    const SizedBox(width: 64),
                  ],
                ),
              ),
              if (info.isNotEmpty)
                Text(
                  info,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: s.muted),
                ),
              const SizedBox(height: 8),
              SizedBox(
                height: 180,
                child: _loading
                    ? const Shimmer(
                        child: Center(
                          child: SkeletonBox(width: 200, height: 56, radius: 16),
                        ),
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            left: 40,
                            right: 40,
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: DashboardStyle.rose.withValues(
                                  alpha: s.isDark ? 0.18 : 0.08,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _wheel(
                                s: s,
                                controller: _intController,
                                count: _maxKg - _minKg + 1,
                                selected: _whole - _minKg,
                                labelOf: (i) => _minKg + i,
                                width: 90,
                                onChanged: (i) => setState(() {
                                  _touched = true;
                                  _error = null;
                                  _whole = _minKg + i;
                                }),
                              ),
                              Text(
                                ',',
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: s.ink,
                                ),
                              ),
                              _wheel(
                                s: s,
                                controller: _decController,
                                count: 10,
                                selected: _tenth,
                                labelOf: (i) => i,
                                width: 64,
                                onChanged: (i) => setState(() {
                                  _touched = true;
                                  _error = null;
                                  _tenth = i;
                                }),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'kg',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: s.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.red.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              AppActionButton(
                label: 'Simpan',
                loadingLabel: 'Menyimpan…',
                loading: _saving,
                onPressed: _loading ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
