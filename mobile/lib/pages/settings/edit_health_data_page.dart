import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/repositories/health_profile_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:mobile/widgets/custom_toast.dart';

/// Halaman "Data Kesehatan & Fisik". Dibuka dari Profil maupun dari popup
/// HealthGate; di-pop dengan `true` setelah data berhasil disimpan.
class EditHealthDataPage extends StatefulWidget {
  const EditHealthDataPage({super.key});

  @override
  State<EditHealthDataPage> createState() => _EditHealthDataPageState();
}

class _EditHealthDataPageState extends State<EditHealthDataPage> {
  static const String _profileCacheKey = 'user_health_profile';
  final _formKey = GlobalKey<FormState>();

  final _targetWeightController = TextEditingController();
  final _currentWeightController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  DateTime _deliveryDate = DateTime.now();

  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  /// True setelah pengguna mengubah isian, agar data dari server tidak menimpanya.
  bool _userEdited = false;

  static final _oneDecimal = NumberFormat('0.0', 'id');

  @override
  void initState() {
    super.initState();
    for (final c in [
      _targetWeightController,
      _currentWeightController,
      _ageController,
      _heightController,
    ]) {
      c.addListener(_markEdited);
    }
    _loadProfile();
    // Ringkasan "Selisih Target" ikut berubah saat angka diketik.
    _targetWeightController.addListener(_refresh);
    _currentWeightController.addListener(_refresh);
  }

  @override
  void dispose() {
    _targetWeightController.dispose();
    _currentWeightController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  void _markEdited() {
    if (!_isLoading) _userEdited = true;
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String _formatDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  void _fillForm(Map<String, dynamic> data) {
    _targetWeightController.text = _numberText(data['target_weight']);
    _currentWeightController.text = _numberText(data['weight']);
    _ageController.text = data['age']?.toString() ?? '';
    _heightController.text = _numberText(data['height']);

    final rawDate = data['delivery_date']?.toString();
    if (rawDate != null && rawDate.isNotEmpty) {
      _deliveryDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
  }

  String _numberText(dynamic value) {
    if (value == null) return '';
    if (value is num) {
      return value == value.roundToDouble()
          ? value.round().toString()
          : value.toString();
    }
    return value.toString();
  }

  /// Offline-first: isi dari SQLite lokal (atau cache) lebih dulu, lalu
  /// segarkan dari server bila tersedia.
  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    final user = await AuthService.instance.currentUser;
    final userId = user?.effectiveId;

    HealthProfileLocal? localProfile;
    if (userId != null) {
      localProfile = await HealthProfileRepository.instance.getProfile(userId);
    }
    if (!mounted) return;

    if (localProfile != null && localProfile.hasAnyHealthField) {
      _fillForm(localProfile.toMap());
    } else {
      final cached = await ApiCacheManager.instance.getCached(_profileCacheKey);
      if (!mounted) return;
      if (cached is Map<String, dynamic>) _fillForm(cached);
    }
    // Form kosong tetap ditampilkan agar bisa diisi saat offline.
    _userEdited = false;
    setState(() => _isLoading = false);

    if (userId == null) return;
    if (localProfile != null && localProfile.syncStatus != SyncStatus.synced) {
      return; // masih ada perubahan lokal yang belum terkirim
    }

    try {
      final remote = await AuthService.instance.fetchProfile();
      final saved = await HealthProfileRepository.instance.upsertFromServer(
        userId,
        remote,
      );
      if (saved != null && saved.isComplete) {
        await AuthService.instance.setHealthDataComplete(true);
      }
      if (!mounted || _userEdited) return;
      setState(() {
        _fillForm(remote);
        _userEdited = false;
      });
    } catch (_) {
      // Tetap memakai data lokal saat offline atau server tidak merespons.
    }
  }

  Future<void> _saveProfile() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) {
      CustomToast.show(
        context,
        'Isi data kesehatan dengan benar',
        isError: true,
      );
      return;
    }

    final user = await AuthService.instance.currentUser;
    if (user == null) {
      if (mounted) {
        CustomToast.show(
          context,
          'Anda belum login. Silakan masuk kembali.',
          isError: true,
        );
      }
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Koma desimal (50,1) diterima; ubah ke titik sebelum di-parse.
      final saved = await HealthProfileRepository.instance.saveLocalProfile(
        userId: user.effectiveId,
        height: _parse(_heightController)!,
        weight: _parse(_currentWeightController)!,
        targetWeight: _parse(_targetWeightController)!,
        age: int.parse(_ageController.text.trim()),
        deliveryDate: _formatDate(_deliveryDate),
      );
      await AuthService.instance.setHealthDataComplete(saved.isComplete);
      unawaited(SyncService.instance.triggerSync());
      if (!mounted) return;
      CustomToast.show(context, 'Data kesehatan berhasil diperbarui');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _deliveryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: isDark
                ? const ColorScheme.dark(
                    primary: AppPalette.rose,
                    onPrimary: Colors.white,
                    surface: darkSurface,
                    onSurface: darkTextPrimary,
                  )
                : const ColorScheme.light(
                    primary: AppPalette.rose,
                    onPrimary: Colors.white,
                    onSurface: Color(0xFF1F1235),
                  ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _deliveryDate) {
      _userEdited = true;
      setState(() => _deliveryDate = picked);
    }
  }

  String? _requiredNumber(
    String? value, {
    required double min,
    required double max,
    required String label,
  }) {
    final text = value?.trim().replaceAll(',', '.') ?? '';
    if (text.isEmpty) return '$label wajib diisi';
    final number = double.tryParse(text);
    if (number == null) return '$label harus berupa angka';
    if (number < min || number > max) {
      return '$label harus antara ${min.toStringAsFixed(0)}–${max.toStringAsFixed(0)}';
    }
    return null;
  }

  String? _requiredAge(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Umur wajib diisi';
    final number = int.tryParse(text);
    if (number == null) return 'Umur harus berupa angka';
    if (number < 12 || number > 80) return 'Umur harus antara 12–80 tahun';
    return null;
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  /// Minggu ke berapa sejak melahirkan.
  int get _postpartumWeeks {
    final days = DateUtils.dateOnly(
      DateTime.now(),
    ).difference(DateUtils.dateOnly(_deliveryDate)).inDays;
    return days < 0 ? 0 : days ~/ 7 + 1;
  }

  /// Label fase pemulihan dari lama sejak melahirkan.
  String get _phaseLabel {
    final weeks = _postpartumWeeks;
    if (weeks == 0) return 'Belum melahirkan';
    if (weeks <= 6) return 'Fase Nifas';
    if (weeks <= 26) return 'Fase Pemulihan';
    return 'Pasca Pemulihan';
  }

  void _showInfo() {
    final s = DashboardStyle.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: s.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kenapa data ini diperlukan?',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Berat, target, tinggi, umur, dan tanggal melahirkan dipakai '
                'untuk menyesuaikan rekomendasi nutrisi, olahraga, perkiraan '
                'kalori, dan perawatan selama masa pemulihan Bunda.',
                style: TextStyle(fontSize: 14, height: 1.5, color: s.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final insets = MediaQuery.paddingOf(context);

    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            _Header(
              topInset: insets.top,
              onBack: () => Navigator.pop(context),
              onInfo: _showInfo,
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppPalette.rose),
                    )
                  : _loadError != null
                  ? _buildErrorState(s)
                  : Form(
                      key: _formKey,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        children: [
                          _summaryCard(s),
                          const SizedBox(height: 14),
                          _SectionCard(
                            icon: Icons.balance_rounded,
                            iconColor: AppPalette.rose,
                            iconBg: AppPalette.roseSoft,
                            title: 'Berat & Target Badan',
                            children: [
                              _NumberField(
                                label: 'Target Berat Badan',
                                badge: 'Goal',
                                controller: _targetWeightController,
                                unit: 'Kg',
                                decimal: true,
                                validator: (v) => _requiredNumber(
                                  v,
                                  min: 30,
                                  max: 200,
                                  label: 'Target berat badan',
                                ),
                              ),
                              const SizedBox(height: 14),
                              _NumberField(
                                label: 'Berat Badan Saat Ini',
                                badge: 'Sekarang',
                                controller: _currentWeightController,
                                unit: 'Kg',
                                decimal: true,
                                validator: (v) => _requiredNumber(
                                  v,
                                  min: 30,
                                  max: 200,
                                  label: 'Berat badan',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _SectionCard(
                            icon: Icons.person_outline_rounded,
                            iconColor: AppPalette.sky,
                            iconBg: AppPalette.skySoft,
                            title: 'Profil Fisik Bunda',
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _NumberField(
                                      label: 'Tinggi Badan',
                                      labelIcon: Icons.straighten_rounded,
                                      controller: _heightController,
                                      unit: 'Cm',
                                      decimal: true,
                                      validator: (v) => _requiredNumber(
                                        v,
                                        min: 100,
                                        max: 220,
                                        label: 'Tinggi badan',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _NumberField(
                                      label: 'Umur',
                                      labelIcon: Icons.schedule_rounded,
                                      controller: _ageController,
                                      unit: 'Tahun',
                                      validator: _requiredAge,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _deliveryCard(s),
                        ],
                      ),
                    ),
            ),
            if (!_isLoading && _loadError == null)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + insets.bottom),
                child: _SaveButton(saving: _isSaving, onTap: _saveProfile),
              ),
          ],
        ),
      ),
    );
  }

  /// Kartu "Selisih Target": status, sisa kg, dan dua kotak Sekarang/Target.
  Widget _summaryCard(DashboardStyle s) {
    final weight = _parse(_currentWeightController);
    final target = _parse(_targetWeightController);
    final diff = weight != null && target != null
        ? (weight - target).abs()
        : null;

    final status = diff == null
        ? 'Lengkapi berat & target'
        : diff < 0.05
        ? 'Target Tercapai'
        : diff <= 2
        ? 'Hampir Tercapai'
        : weight! > target!
        ? 'Menuju Target (turun)'
        : 'Menuju Target (naik)';

    String kg(double? v) => v == null ? '–' : _oneDecimal.format(v);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: s.isDark
              ? s.hairline
              : AppPalette.rose.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _IconTile(
                icon: Icons.bolt_rounded,
                color: AppPalette.rose,
                bg: AppPalette.roseSoft,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selisih Target',
                      style: TextStyle(fontSize: 12, color: s.muted),
                    ),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                      ),
                    ),
                  ],
                ),
              ),
              if (diff != null)
                _Pill(
                  text: diff < 0.05 ? 'Tercapai' : 'Sisa ${kg(diff)} Kg',
                  color: AppPalette.rose,
                  bg: s.isDark
                      ? AppPalette.rose.withValues(alpha: 0.2)
                      : AppPalette.roseSoft,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            color: s.isDark ? s.hairline : AppPalette.cardBorder,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MiniFigure(
                  label: 'Sekarang',
                  value: kg(weight),
                  highlight: false,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniFigure(
                  label: 'Target',
                  value: kg(target),
                  highlight: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Kartu "Riwayat Persalinan" dengan garis aksen pink di kiri.
  Widget _deliveryCard(DashboardStyle s) {
    return Container(
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: s.isDark ? s.hairline : AppPalette.cardBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: AppPalette.rose),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const _IconTile(
                          icon: Icons.calendar_month_outlined,
                          color: AppPalette.rose,
                          bg: AppPalette.roseSoft,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Riwayat Persalinan',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: s.ink,
                            ),
                          ),
                        ),
                        _Pill(
                          text: _phaseLabel,
                          color: AppPalette.sky,
                          bg: s.isDark
                              ? AppPalette.sky.withValues(alpha: 0.2)
                              : AppPalette.skySoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Tanggal Terakhir Melahirkan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: s.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: s.isDark ? s.track : const Color(0xFFF6F7FB),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: s.isDark
                              ? s.hairline
                              : const Color(0xFFE8EAF2),
                        ),
                      ),
                      child: InkWell(
                        onTap: () => _selectDate(context),
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.event_note_rounded,
                                size: 19,
                                color: s.muted,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  DateFormat(
                                    'd MMMM yyyy',
                                    'id',
                                  ).format(_deliveryDate),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: s.ink,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: s.muted),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_postpartumWeeks > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Minggu ke-$_postpartumWeeks setelah melahirkan',
                        style: TextStyle(fontSize: 12, color: s.muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(DashboardStyle s) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _loadError ?? 'Gagal memuat data kesehatan',
              textAlign: TextAlign.center,
              style: TextStyle(color: s.muted, fontSize: 15),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: _loadProfile,
              child: const Text(
                'Coba lagi',
                style: TextStyle(
                  color: AppPalette.rose,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Header ────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({
    required this.topInset,
    required this.onBack,
    required this.onInfo,
  });

  final double topInset;
  final VoidCallback onBack;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, topInset + 14, 16, 6),
      child: Row(
        children: [
          _CircleButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Kembali',
            onTap: onBack,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Data Kesehatan & Fisik',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: s.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: s.isDark
                        ? AppPalette.rose.withValues(alpha: 0.2)
                        : AppPalette.roseFaint,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: AppPalette.rose.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(radius: 3, backgroundColor: AppPalette.rose),
                      SizedBox(width: 6),
                      Text(
                        'Profil Pascasalin',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.rose,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _CircleButton(
            icon: Icons.info_outline_rounded,
            tooltip: 'Info',
            onTap: onInfo,
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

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
            child: Icon(icon, size: 22, color: s.ink),
          ),
        ),
      ),
    );
  }
}

// ── Komponen kecil ────────────────────────────────────────────

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color, required this.bg});

  final IconData icon;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: s.isDark ? color.withValues(alpha: 0.2) : bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 19, color: color),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color, required this.bg});

  final String text;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _MiniFigure extends StatelessWidget {
  const _MiniFigure({
    required this.label,
    required this.value,
    required this.highlight,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final color = highlight ? AppPalette.rose : s.ink;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: highlight
            ? (s.isDark
                  ? AppPalette.rose.withValues(alpha: 0.15)
                  : AppPalette.roseFaint)
            : (s.isDark ? s.track : const Color(0xFFF6F7FB)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight
              ? AppPalette.rose.withValues(alpha: 0.35)
              : (s.isDark ? s.hairline : const Color(0xFFE8EAF2)),
        ),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: highlight ? AppPalette.rose : s.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                TextSpan(
                  text: ' kg',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: highlight ? AppPalette.rose : s.muted,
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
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
                  color: AppPalette.rose.withValues(alpha: 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _IconTile(icon: icon, color: iconColor, bg: iconBg),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.controller,
    required this.unit,
    this.badge,
    this.labelIcon,
    this.decimal = false,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final String unit;
  final String? badge;
  final IconData? labelIcon;
  final bool decimal;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: s.isDark ? s.hairline : const Color(0xFFE8EAF2),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (labelIcon != null) ...[
              Icon(labelIcon, size: 15, color: AppPalette.sky),
              const SizedBox(width: 5),
            ],
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: s.ink,
                ),
              ),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: s.isDark
                      ? AppPalette.rose.withValues(alpha: 0.2)
                      : AppPalette.roseFaint,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppPalette.rose.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.rose,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(decimal ? r'[0-9.,]' : r'[0-9]'),
            ),
          ],
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: s.ink,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: s.isDark ? s.track : const Color(0xFFF6F7FB),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: fieldBorder,
            enabledBorder: fieldBorder,
            focusedBorder: fieldBorder.copyWith(
              borderSide: const BorderSide(color: AppPalette.rose, width: 1.4),
            ),
            errorBorder: fieldBorder.copyWith(
              borderSide: const BorderSide(color: Color(0xFFD64545)),
            ),
            focusedErrorBorder: fieldBorder.copyWith(
              borderSide: const BorderSide(
                color: Color(0xFFD64545),
                width: 1.4,
              ),
            ),
            suffixText: unit,
            suffixStyle: TextStyle(
              color: s.muted,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.saving, required this.onTap});

  final bool saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppPalette.buttonGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppPalette.rose.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: saving ? null : onTap,
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 56,
            child: Center(
              child: saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Simpan Perubahan Data',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
