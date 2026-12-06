import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/widgets/custom_toast.dart';

/// Pop-up untuk memperbarui berat badan saat ini. Nilai yang tersimpan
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
  static const double _min = 30;
  static const double _max = 200;
  static const double _step = 0.1;
  static final _kg = NumberFormat('#,##0.#', 'id');

  final _controller = TextEditingController();
  double? _previous;
  double? _target;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await AuthService.instance.fetchProfile();
      if (!mounted) return;
      final weight = (data['weight'] as num?)?.toDouble();
      setState(() {
        _previous = weight;
        _target = (data['target_weight'] as num?)?.toDouble();
        _controller.text = _format(weight ?? 60);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _controller.text = _format(60);
        _loading = false;
      });
    }
  }

  static String _format(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

  double? get _value => double.tryParse(_controller.text.trim().replaceAll(',', '.'));

  void _nudge(double delta) {
    final v = ((_value ?? _previous ?? 60) + delta).clamp(_min, _max);
    setState(() {
      _controller.text = _format((v * 10).roundToDouble() / 10);
      _error = null;
    });
  }

  Future<void> _save() async {
    final v = _value;
    if (v == null || v < _min || v > _max) {
      setState(() => _error = 'Berat badan harus antara 30–200 kg');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await AuthService.instance.updateWeight((v * 10).roundToDouble() / 10);
      if (!mounted) return;
      final prev = _previous;
      final change = prev == null || (saved - prev).abs() < 0.05
          ? ''
          : saved < prev
              ? ' (turun ${_kg.format(prev - saved)} kg)'
              : ' (naik ${_kg.format(saved - prev)} kg)';
      Navigator.pop(context, 'Berat badan diperbarui: ${_kg.format(saved)} kg$change');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final info = [
      if (_previous != null) 'Terakhir ${_kg.format(_previous)} kg',
      if (_target != null) 'Target ${_kg.format(_target)} kg',
    ].join(' · ');

    Widget stepButton(IconData icon, double delta, String tip) => SizedBox(
          width: 56,
          height: 56,
          child: IconButton.filled(
            onPressed: _loading || _saving ? null : () => _nudge(delta),
            tooltip: tip,
            style: IconButton.styleFrom(
              backgroundColor: DashboardStyle.rose.withValues(alpha: s.isDark ? 0.25 : 0.1),
              foregroundColor: DashboardStyle.rose,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            icon: Icon(icon, size: 26),
          ),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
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
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: DashboardStyle.rose.withValues(alpha: s.isDark ? 0.25 : 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.monitor_weight_outlined, color: DashboardStyle.rose),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Perbarui berat badan',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: s.ink),
                          ),
                          if (info.isNotEmpty)
                            Text(info, style: TextStyle(fontSize: 13, color: s.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    stepButton(Icons.remove_rounded, -_step, 'Kurangi 0,1 kg'),
                    Expanded(
                      child: _loading
                          ? const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                IntrinsicWidth(
                                  child: TextField(
                                    controller: _controller,
                                    textAlign: TextAlign.center,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                                      LengthLimitingTextInputFormatter(5),
                                    ],
                                    onChanged: (_) => setState(() => _error = null),
                                    onSubmitted: (_) => _save(),
                                    style: TextStyle(
                                      fontSize: 44,
                                      fontWeight: FontWeight.w800,
                                      color: s.ink,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'kg',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: s.muted),
                                ),
                              ],
                            ),
                    ),
                    stepButton(Icons.add_rounded, _step, 'Tambah 0,1 kg'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _error ?? 'Ketuk angka untuk mengetik langsung. Batas 30–200 kg.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _error != null ? Colors.red.shade600 : s.faint,
                    fontWeight: _error != null ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _loading || _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: DashboardStyle.rose,
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    _saving ? 'Menyimpan…' : 'Simpan',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
