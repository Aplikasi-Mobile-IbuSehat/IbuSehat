import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile/theme/app_colors.dart';

class BMICalculatorPage extends StatefulWidget {
  const BMICalculatorPage({super.key});

  @override
  State<BMICalculatorPage> createState() => _BMICalculatorPageState();
}

class _BMICalculatorPageState extends State<BMICalculatorPage> {
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _ageController = TextEditingController();
  final _waistController = TextEditingController();

  double? _bmi;
  double? _bodyFat;
  double? _whtr;

  String _bmiStatus = '';
  Color _bmiStatusColor = Colors.grey;

  String _bodyFatStatus = '';
  Color _bodyFatStatusColor = Colors.grey;

  String _whtrStatus = '';
  Color _whtrStatusColor = Colors.grey;

  static double? _parseDecimal(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  void _calculateAll() {
    final weight = _parseDecimal(_weightController.text);
    final height = _parseDecimal(_heightController.text);
    final age = _parseDecimal(_ageController.text);
    final waist = _parseDecimal(_waistController.text);

    // Validasi rentang fisiologis wajar agar input parsial (mis. "1" dari "160")
    // tidak menghasilkan angka ekstrem, serta mereset kartu saat field dikosongkan.
    final validWeight = weight != null && weight >= 20 && weight <= 300;
    final validHeight = height != null && height >= 100 && height <= 250;
    final validAge = age != null && age >= 12 && age <= 100;
    final validWaist = waist != null && waist >= 40 && waist <= 200;

    setState(() {
      // 1. BMI — hanya membutuhkan berat & tinggi (independen dari umur)
      if (validWeight && validHeight) {
        final rawBmi = weight / math.pow(height / 100, 2);
        // Bulatkan 1 desimal terlebih dahulu agar batas klasifikasi (18.5, 25.0, 30.0)
        // selalu 100% konsisten dengan angka yang tampil di layar & tabel klasifikasi.
        final roundedBmi = (rawBmi * 10).roundToDouble() / 10;
        _bmi = roundedBmi;
        _updateBMIStatus(roundedBmi);

        // 2. Body Fat % — Deurenberg et al. (1991), wanita dewasa:
        // BF% = 1.20 × BMI + 0.23 × Age − 5.4
        if (validAge) {
          final rawBf = (1.20 * rawBmi + 0.23 * age - 5.4).clamp(3.0, 75.0);
          final roundedBf = (rawBf * 10).roundToDouble() / 10;
          _bodyFat = roundedBf;
          _updateBodyFatStatus(roundedBf);
        } else {
          _bodyFat = null;
          _bodyFatStatus = '';
          _bodyFatStatusColor = Colors.grey;
        }
      } else {
        _bmi = null;
        _bmiStatus = '';
        _bmiStatusColor = Colors.grey;

        _bodyFat = null;
        _bodyFatStatus = '';
        _bodyFatStatusColor = Colors.grey;
      }

      // 3. WHtR — hanya membutuhkan lingkar pinggang & tinggi badan
      if (validWaist && validHeight) {
        final rawWhtr = waist / height;
        // Bulatkan 2 desimal agar batas klasifikasi (0.40, 0.50, 0.60)
        // konsisten dengan angka yang ditampilkan (toStringAsFixed(2)).
        final roundedWhtr = (rawWhtr * 100).roundToDouble() / 100;
        _whtr = roundedWhtr;
        _updateWHtRStatus(roundedWhtr);
      } else {
        _whtr = null;
        _whtrStatus = '';
        _whtrStatusColor = Colors.grey;
      }
    });
  }

  void _updateBMIStatus(double bmi) {
    if (bmi < 18.5) {
      _bmiStatus = 'Kekurangan Berat Badan';
      _bmiStatusColor = AppPalette.sky;
    } else if (bmi >= 18.5 && bmi < 25.0) {
      _bmiStatus = 'Normal (Ideal)';
      _bmiStatusColor = AppPalette.green;
    } else if (bmi >= 25.0 && bmi < 30.0) {
      _bmiStatus = 'Kelebihan Berat Badan';
      _bmiStatusColor = AppPalette.amber;
    } else {
      _bmiStatus = 'Obesitas';
      _bmiStatusColor = AppPalette.roseDeep;
    }
  }

  void _updateBodyFatStatus(double bodyFat) {
    // Klasifikasi persentase lemak tubuh wanita (ACE):
    // < 14.0% Rendah, 14.0–20.9% Atletis, 21.0–24.9% Bugar,
    // 25.0–31.9% Normal, ≥ 32.0% Tinggi.
    if (bodyFat < 14.0) {
      _bodyFatStatus = 'Rendah (Lemak Esensial)';
      _bodyFatStatusColor = AppPalette.sky;
    } else if (bodyFat >= 14.0 && bodyFat < 21.0) {
      _bodyFatStatus = 'Atletis';
      _bodyFatStatusColor = AppPalette.green;
    } else if (bodyFat >= 21.0 && bodyFat < 25.0) {
      _bodyFatStatus = 'Bugar (Ideal)';
      _bodyFatStatusColor = AppPalette.green;
    } else if (bodyFat >= 25.0 && bodyFat < 32.0) {
      _bodyFatStatus = 'Normal (Cukup)';
      _bodyFatStatusColor = AppPalette.amber;
    } else {
      _bodyFatStatus = 'Tinggi (Berlebih)';
      _bodyFatStatusColor = AppPalette.roseDeep;
    }
  }

  void _updateWHtRStatus(double whtr) {
    // Klasifikasi WHtR (Ashwell / NICE):
    // < 0.40 Terlalu Ramping, 0.40–0.49 Sehat, 0.50–0.59 Risiko Meningkat, ≥ 0.60 Risiko Tinggi.
    if (whtr < 0.40) {
      _whtrStatus = 'Terlalu Ramping (Kurang)';
      _whtrStatusColor = AppPalette.sky;
    } else if (whtr >= 0.40 && whtr < 0.50) {
      _whtrStatus = 'Risiko Rendah (Sehat)';
      _whtrStatusColor = AppPalette.green;
    } else if (whtr >= 0.50 && whtr < 0.60) {
      _whtrStatus = 'Risiko Meningkat';
      _whtrStatusColor = AppPalette.amber;
    } else {
      _whtrStatus = 'Risiko Tinggi';
      _whtrStatusColor = AppPalette.roseDeep;
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    _ageController.dispose();
    _waistController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Kalkulator Kesehatan',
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
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomSafe + 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInputSection(isDark),
              const SizedBox(height: 24),
              _buildBMIResultCard(isDark),
              const SizedBox(height: 14),
              _buildBodyFatCard(isDark),
              const SizedBox(height: 14),
              _buildWHtRSection(isDark),
              const SizedBox(height: 28),
              _buildBMITable(isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputSection(bool isDark) {
    final surface = isDark ? darkSurface : lightSurface;
    final border = isDark ? darkBorder : AppPalette.cardBorder;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          _buildInputField(
            label: 'Berat Badan',
            controller: _weightController,
            unit: 'Kg',
            hint: '30 – 200',
            isDark: isDark,
            allowDecimal: true,
            onChanged: (_) => _calculateAll(),
          ),
          const SizedBox(height: 16),
          _buildInputField(
            label: 'Tinggi Badan',
            controller: _heightController,
            unit: 'Cm',
            hint: '100 – 220',
            isDark: isDark,
            allowDecimal: true,
            onChanged: (_) => _calculateAll(),
          ),
          const SizedBox(height: 16),
          _buildInputField(
            label: 'Umur',
            controller: _ageController,
            unit: 'Tahun',
            hint: '12 – 80',
            isDark: isDark,
            allowDecimal: false,
            onChanged: (_) => _calculateAll(),
          ),
          const SizedBox(height: 16),
          _buildInputField(
            label: 'Lingkar Pinggang',
            controller: _waistController,
            unit: 'Cm',
            hint: 'Kosongkan jika belum diukur',
            isDark: isDark,
            allowDecimal: true,
            onChanged: (_) => _calculateAll(),
            isOptional: true,
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String unit,
    required String hint,
    required bool isDark,
    required bool allowDecimal,
    required ValueChanged<String> onChanged,
    bool isOptional = false,
  }) {
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final fieldBg = isDark ? darkBackground : AppPalette.sheet;
    final border = isDark ? darkBorder : AppPalette.cardBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            if (isOptional) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark ? darkBorder : AppPalette.track,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Opsional',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
            inputFormatters: [
              allowDecimal
                  ? FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*[.,]?\d*'),
                    )
                  : FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: onChanged,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              filled: false,
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: textSecondary,
              ),
              suffixText: unit,
              suffixStyle: TextStyle(
                color: textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBMIResultCard(bool isDark) {
    final hasBmi = _bmi != null;
    final gradient = hasBmi
        ? LinearGradient(
            colors: [_bmiStatusColor.withValues(alpha: 0.86), _bmiStatusColor],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : AppPalette.buttonGradient;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Text(
            'SKOR BMI ANDA',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasBmi ? _bmi!.toStringAsFixed(1) : '—',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 54,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
              height: 1.05,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              hasBmi ? _bmiStatus : 'Isi berat & tinggi untuk melihat hasil',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyFatCard(bool isDark) {
    final surface = isDark ? darkSurface : lightSurface;
    final border = isDark ? darkBorder : AppPalette.cardBorder;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final badgeColor = _bodyFat != null ? _bodyFatStatusColor : AppPalette.rose;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.favorite_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Estimasi Lemak Tubuh',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _bodyFat != null ? '${_bodyFat!.toStringAsFixed(1)}%' : '— %',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.8,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                if (_bodyFat != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _bodyFatStatusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _bodyFatStatus,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _bodyFatStatusColor,
                      ),
                    ),
                  )
                else
                  Text(
                    'Isi berat, tinggi & umur',
                    style: TextStyle(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWHtRSection(bool isDark) {
    final surface = isDark ? darkSurface : lightSurface;
    final border = isDark ? darkBorder : AppPalette.cardBorder;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;

    if (_whtr == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppPalette.sky,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.straighten_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Tambahkan lingkar pinggang untuk analisis risiko lemak perut (WHtR) yang lebih akurat.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: textSecondary,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _whtrStatusColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.straighten_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rasio Pinggang-Tinggi (WHtR)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _whtr!.toStringAsFixed(2),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.8,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _whtrStatusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _whtrStatus,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _whtrStatusColor,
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

  Widget _buildBMITable(bool isDark) {
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final surface = isDark ? darkSurface : lightSurface;
    final border = isDark ? darkBorder : AppPalette.cardBorder;
    final bmi = _bmi;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Klasifikasi BMI',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _buildTableItem(
                'Kurang',
                '< 18.5',
                AppPalette.sky,
                isActive: bmi != null && bmi < 18.5,
                isDark: isDark,
              ),
              _buildTableItem(
                'Normal (Ideal)',
                '18.5 – 24.9',
                AppPalette.green,
                isActive: bmi != null && bmi >= 18.5 && bmi < 25.0,
                isDark: isDark,
              ),
              _buildTableItem(
                'Kelebihan',
                '25.0 – 29.9',
                AppPalette.amber,
                isActive: bmi != null && bmi >= 25.0 && bmi < 30.0,
                isDark: isDark,
              ),
              _buildTableItem(
                'Obesitas',
                '≥ 30.0',
                AppPalette.roseDeep,
                isActive: bmi != null && bmi >= 30.0,
                isDark: isDark,
                isLast: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTableItem(
    String label,
    String range,
    Color color, {
    required bool isDark,
    bool isActive = false,
    bool isLast = false,
  }) {
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final divider = isDark ? darkBorder : AppPalette.cardBorder;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: isDark ? 0.16 : 0.08) : null,
        border: Border(
          bottom: isLast ? BorderSide.none : BorderSide(color: divider),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          Text(
            range,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: isActive ? color : textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}