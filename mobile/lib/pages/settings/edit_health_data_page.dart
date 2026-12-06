import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/repositories/health_profile_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Halaman "Data Kesehatan". Dibuka dari Profil maupun dari popup HealthGate;
/// di-pop dengan `true` setelah data berhasil disimpan.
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

  final _targetWeightFocus = FocusNode();
  final _currentWeightFocus = FocusNode();
  final _ageFocus = FocusNode();
  final _heightFocus = FocusNode();

  DateTime _deliveryDate = DateTime.now();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasLoadedData = false;
  bool _userEdited = false;

  @override
  void initState() {
    super.initState();
    for (final ctrl in [
      _targetWeightController,
      _currentWeightController,
      _ageController,
      _heightController,
    ]) {
      ctrl.addListener(_markEdited);
    }
    _loadProfile();
  }

  void _markEdited() {
    if (!_isLoading) {
      _userEdited = true;
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _targetWeightController,
      _currentWeightController,
      _ageController,
      _heightController,
    ]) {
      ctrl.removeListener(_markEdited);
    }
    _targetWeightController.dispose();
    _currentWeightController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _targetWeightFocus.dispose();
    _currentWeightFocus.dispose();
    _ageFocus.dispose();
    _heightFocus.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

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

  Future<void> _loadProfile() async {
    final user = await AuthService.instance.currentUser;
    final userId = user?.effectiveId;

    HealthProfileLocal? localProfile;
    if (userId != null) {
      localProfile = await HealthProfileRepository.instance.getProfile(userId);
    }

    if (!mounted) return;

    if (localProfile != null && localProfile.hasAnyHealthField) {
      _fillForm(localProfile.toMap());
      _userEdited = false;
      setState(() {
        _hasLoadedData = true;
        _isLoading = false;
      });
    } else {
      final cached = await ApiCacheManager.instance.getCached(_profileCacheKey);
      if (!mounted) return;
      if (cached is Map<String, dynamic>) {
        _fillForm(cached);
        _userEdited = false;
        setState(() {
          _hasLoadedData = true;
          _isLoading = false;
        });
      } else {
        // Tampilkan form kosong langsung agar pengguna tetap bisa mengisi saat offline.
        setState(() {
          _hasLoadedData = true;
          _isLoading = false;
        });
      }
    }

    if (userId == null) return;
    if (localProfile != null && localProfile.syncStatus != SyncStatus.synced) {
      return;
    }

    try {
      final remote = await AuthService.instance.fetchProfile();
      final saved = await HealthProfileRepository.instance
          .upsertFromServer(userId, remote);
      if (saved != null && saved.isComplete) {
        await AuthService.instance.setHealthDataComplete(true);
      }
      if (!mounted || _userEdited) return;
      setState(() {
        _fillForm(remote);
        _userEdited = false;
        _hasLoadedData = true;
        _isLoading = false;
      });
    } catch (_) {
      // Tetap gunakan data SQLite lokal saat offline atau server tidak merespons.
    }
  }

  Future<void> _saveProfile() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      CustomToast.show(context, 'Isi data kesehatan dengan benar', isError: true);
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
      final height = double.parse(_heightController.text.trim());
      final weight = double.parse(_currentWeightController.text.trim());
      final targetWeight = double.parse(_targetWeightController.text.trim());
      final age = int.parse(_ageController.text.trim());
      final deliveryDateStr = _formatDate(_deliveryDate);

      final saved = await HealthProfileRepository.instance.saveLocalProfile(
        userId: user.effectiveId,
        height: height,
        weight: weight,
        targetWeight: targetWeight,
        age: age,
        deliveryDate: deliveryDateStr,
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
        'Gagal menyimpan data kesehatan',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    FocusScope.of(context).unfocus();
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
                    onSurface: lightTextPrimary,
                  ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _deliveryDate) {
      _userEdited = true;
      setState(() {
        _deliveryDate = picked;
      });
    }
  }

  static String? _requiredNumber(
    String? value, {
    required double min,
    required double max,
    required String label,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label wajib diisi';
    final number = double.tryParse(text);
    if (number == null) return '$label harus berupa angka';
    if (number < min || number > max) {
      return '$label harus antara ${min.toStringAsFixed(0)}–${max.toStringAsFixed(0)}';
    }
    return null;
  }

  static String? _requiredAge(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Umur wajib diisi';
    final number = int.tryParse(text);
    if (number == null) return 'Umur harus berupa angka';
    if (number < 12 || number > 80) return 'Umur harus antara 12–80 tahun';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final surface = isDark ? darkSurface : lightSurface;
    final cardBorder = isDark ? darkBorder : AppPalette.cardBorder;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Data Kesehatan',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: textPrimary,
            size: 19,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading && !_hasLoadedData
          ? _buildSkeleton(isDark)
          : Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => FocusScope.of(context).unfocus(),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        12,
                        20,
                        bottomSafe + 96,
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHealthSummaryHero(),
                            const SizedBox(height: 24),
                            _buildSectionTitle(
                              'Target & Berat Badan',
                              textPrimary,
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: surface,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: cardBorder),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  RepaintBoundary(
                                    child: _HealthMetricRow(
                                      label: 'Berat Badan Saat Ini',
                                      controller: _currentWeightController,
                                      focusNode: _currentWeightFocus,
                                      nextFocusNode: _targetWeightFocus,
                                      unit: 'Kg',
                                      isDark: isDark,
                                      allowDecimal: true,
                                      validator: (v) => _requiredNumber(
                                        v,
                                        min: 30,
                                        max: 200,
                                        label: 'Berat badan',
                                      ),
                                    ),
                                  ),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    indent: 18,
                                    endIndent: 18,
                                    color: cardBorder,
                                  ),
                                  RepaintBoundary(
                                    child: _HealthMetricRow(
                                      label: 'Target Berat Badan',
                                      controller: _targetWeightController,
                                      focusNode: _targetWeightFocus,
                                      nextFocusNode: _heightFocus,
                                      unit: 'Kg',
                                      isDark: isDark,
                                      allowDecimal: true,
                                      validator: (v) => _requiredNumber(
                                        v,
                                        min: 30,
                                        max: 200,
                                        label: 'Target berat badan',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            _buildSectionTitle('Informasi Tubuh', textPrimary),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: surface,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: cardBorder),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  RepaintBoundary(
                                    child: _HealthMetricRow(
                                      label: 'Tinggi Badan',
                                      controller: _heightController,
                                      focusNode: _heightFocus,
                                      nextFocusNode: _ageFocus,
                                      unit: 'Cm',
                                      isDark: isDark,
                                      allowDecimal: true,
                                      validator: (v) => _requiredNumber(
                                        v,
                                        min: 100,
                                        max: 220,
                                        label: 'Tinggi badan',
                                      ),
                                    ),
                                  ),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    indent: 18,
                                    endIndent: 18,
                                    color: cardBorder,
                                  ),
                                  RepaintBoundary(
                                    child: _HealthMetricRow(
                                      label: 'Umur',
                                      controller: _ageController,
                                      focusNode: _ageFocus,
                                      nextFocusNode: null,
                                      unit: 'Tahun',
                                      isDark: isDark,
                                      allowDecimal: false,
                                      validator: _requiredAge,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            _buildSectionTitle(
                              'Riwayat Persalinan',
                              textPrimary,
                            ),
                            const SizedBox(height: 10),
                            RepaintBoundary(
                              child: _buildDateCard(
                                surface: surface,
                                cardBorder: cardBorder,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: bottomSafe + 16,
                  child: RepaintBoundary(
                    child: _buildStickyPillButton(),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSectionTitle(String title, Color textPrimary) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        letterSpacing: -0.2,
      ),
    );
  }

  Widget _buildHealthSummaryHero() {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _currentWeightController,
        _targetWeightController,
        _heightController,
      ]),
      builder: (context, _) {
        final weight = double.tryParse(_currentWeightController.text.trim());
        final target = double.tryParse(_targetWeightController.text.trim());
        final height = double.tryParse(_heightController.text.trim());

        final hasBmiData = weight != null &&
            weight >= 20 &&
            weight <= 300 &&
            height != null &&
            height >= 100 &&
            height <= 250;
        final bmi = hasBmiData
            ? ((weight / ((height / 100) * (height / 100))) * 10)
                    .roundToDouble() /
                10
            : null;

        final String bmiCategory;
        if (bmi == null) {
          bmiCategory = '';
        } else if (bmi < 18.5) {
          bmiCategory = 'Kurus';
        } else if (bmi >= 18.5 && bmi < 25.0) {
          bmiCategory = 'Ideal';
        } else if (bmi >= 25.0 && bmi < 30.0) {
          bmiCategory = 'Berlebih';
        } else {
          bmiCategory = 'Obesitas';
        }

        String? targetDeltaText;
        if (hasBmiData && target != null && target > 0) {
          final diff = weight - target;
          if (diff.abs() < 0.05) {
            targetDeltaText = 'Target tercapai';
          } else if (diff > 0) {
            targetDeltaText = 'Turun ${diff.toStringAsFixed(1)} kg';
          } else {
            targetDeltaText = 'Naik ${diff.abs().toStringAsFixed(1)} kg';
          }
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          decoration: BoxDecoration(
            gradient: AppPalette.buttonGradient,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'RINGKASAN KESEHATAN',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.80),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 10),
              if (bmi != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              bmi.toStringAsFixed(1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.0,
                                height: 1.0,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                bmiCategory,
                                style: const TextStyle(
                                  color: AppPalette.maroon,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'IMT Saat Ini',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.84),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    if (target != null && target > 0)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Target ${_formatCompactNumber(target)} kg',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (targetDeltaText != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              targetDeltaText,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.84),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                )
              else ...[
                const Text(
                  'Lengkapi profil tubuhmu',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Digunakan untuk menyesuaikan target kalori, latihan, dan asisten AI.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.86),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _formatCompactNumber(double value) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(1);
  }

  Widget _buildSkeleton(bool isDark) {
    final shimmerBase =
        isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEEEEEE);
    final shimmerHighlight =
        isDark ? const Color(0xFF3A3A3A) : const Color(0xFFFFFFFF);
    final blockColor =
        isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE5E5EA);
    final surface = isDark ? darkSurface : lightSurface;
    final cardBorder = isDark ? darkBorder : AppPalette.cardBorder;

    return Skeletonizer(
      enabled: true,
      effect: ShimmerEffect(
        baseColor: shimmerBase,
        highlightColor: shimmerHighlight,
        duration: const Duration(milliseconds: 1200),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 108,
              width: double.infinity,
              decoration: BoxDecoration(
                color: blockColor,
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              height: 16,
              width: 150,
              decoration: BoxDecoration(
                color: blockColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 10),
            _buildSkeletonGroupCard(
              rows: 2,
              surface: surface,
              cardBorder: cardBorder,
              blockColor: blockColor,
            ),
            const SizedBox(height: 24),
            Container(
              height: 16,
              width: 130,
              decoration: BoxDecoration(
                color: blockColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 10),
            _buildSkeletonGroupCard(
              rows: 2,
              surface: surface,
              cardBorder: cardBorder,
              blockColor: blockColor,
            ),
            const SizedBox(height: 24),
            Container(
              height: 16,
              width: 145,
              decoration: BoxDecoration(
                color: blockColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 10),
            _buildSkeletonGroupCard(
              rows: 1,
              surface: surface,
              cardBorder: cardBorder,
              blockColor: blockColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonGroupCard({
    required int rows,
    required Color surface,
    required Color cardBorder,
    required Color blockColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        children: List.generate(rows, (index) {
          return Column(
            children: [
              if (index > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 18,
                  endIndent: 18,
                  color: cardBorder,
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 12,
                            width: 120,
                            decoration: BoxDecoration(
                              color: blockColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 16,
                            width: 72,
                            decoration: BoxDecoration(
                              color: blockColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 24,
                      width: 38,
                      decoration: BoxDecoration(
                        color: blockColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildDateCard({
    required Color surface,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: () => _selectDate(context),
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: cardBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tanggal Terakhir Melahirkan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      DateFormat('dd MMMM yyyy', 'id').format(_deliveryDate),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Ubah',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppPalette.rose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStickyPillButton() {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _saveProfile,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.rose,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppPalette.rose.withValues(alpha: 0.6),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const StadiumBorder(),
        ),
        child: _isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Text(
                'Simpan Perubahan',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
      ),
    );
  }
}

/// Baris metrik kesehatan terpisah (const constructor) agar perubahan fokus pada
/// satu field tidak memicu rebuild pada field lain saat keyboard muncul.
class _HealthMetricRow extends StatelessWidget {
  const _HealthMetricRow({
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.nextFocusNode,
    required this.unit,
    required this.isDark,
    required this.allowDecimal,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final FocusNode? nextFocusNode;
  final String unit;
  final bool isDark;
  final bool allowDecimal;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final unitBadgeBg = isDark ? darkBorder : AppPalette.track;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => focusNode.requestFocus(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  TextFormField(
                    controller: controller,
                    focusNode: focusNode,
                    keyboardType:
                        TextInputType.numberWithOptions(decimal: allowDecimal),
                    textInputAction: nextFocusNode != null
                        ? TextInputAction.next
                        : TextInputAction.done,
                    inputFormatters: [
                      allowDecimal
                          ? FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            )
                          : FilteringTextInputFormatter.digitsOnly,
                    ],
                    onFieldSubmitted: (_) {
                      if (nextFocusNode != null) {
                        nextFocusNode!.requestFocus();
                      } else {
                        focusNode.unfocus();
                      }
                    },
                    validator: validator,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                      letterSpacing: -0.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 2),
                      hintText: '0',
                      hintStyle: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                      errorStyle: const TextStyle(
                        fontSize: 11.5,
                        height: 1.2,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: unitBadgeBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                unit,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
