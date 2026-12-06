import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mobile/models/water_intake_model.dart';
import 'package:mobile/services/water_intake_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/custom_toast.dart';

class WaterIntakePage extends StatefulWidget {
  final int currentIntake;
  final int goalIntake;
  final ValueChanged<int> onAddWater;

  const WaterIntakePage({
    super.key,
    required this.currentIntake,
    required this.goalIntake,
    required this.onAddWater,
  });

  @override
  State<WaterIntakePage> createState() => _WaterIntakePageState();
}

class _WaterIntakePageState extends State<WaterIntakePage> {
  static const Color _brandAccent = AppPalette.rose;

  final _service = WaterIntakeService.instance;
  final TextEditingController _customController = TextEditingController();
  final FocusNode _customFocusNode = FocusNode();

  late int _currentIntake;
  int _pendingDelta = 0;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentIntake = widget.currentIntake;
  }

  @override
  void dispose() {
    _customController.dispose();
    _customFocusNode.dispose();
    super.dispose();
  }

  int get _displayIntake => (_currentIntake + _pendingDelta).clamp(0, 99999);
  double get _progress => (_displayIntake / widget.goalIntake).clamp(0.0, 1.0);
  bool get _hasPendingChanges => _pendingDelta != 0;

  void _addWater(int amount) {
    if (amount <= 0) return;
    setState(() => _pendingDelta += amount);
    widget.onAddWater(amount);
  }

  void _submitCustomWater() {
    final amount = int.tryParse(_customController.text.trim()) ?? 0;
    if (amount <= 0) return;
    _customFocusNode.unfocus();
    _customController.clear();
    _addWater(amount);
  }

  Future<bool> _onWillPop() async {
    if (!_hasPendingChanges || _isSaving) return true;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    final confirm = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: isDark ? darkSurface : lightSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Ada perubahan belum disimpan',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: isDark ? darkTextPrimary : lightTextPrimary,
          ),
        ),
        content: Text(
          'Mau simpan perubahan sebelum keluar?',
          style: TextStyle(
            color: isDark ? darkTextSecondary : lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: Text(
              'Buang',
              style: TextStyle(
                color: isDark ? darkTextSecondary : lightTextSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _brandAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text(
              'Simpan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm == 'save') {
      await _save(popAfter: false);
      return true;
    } else if (confirm == 'discard') {
      if (_pendingDelta != 0) widget.onAddWater(-_pendingDelta);
      return true;
    }

    return false;
  }

  Future<void> _save({bool popAfter = true}) async {
    _customFocusNode.unfocus();
    if (!_hasPendingChanges) {
      if (popAfter && mounted) Navigator.pop(context);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final WaterIntakeModel updated;

      if (_pendingDelta > 0) {
        updated = await _service.addWaterIntake(_pendingDelta);
      } else {
        updated = await _service.reduceWaterIntake(_pendingDelta.abs());
      }

      if (mounted) {
        setState(() {
          _currentIntake = updated.waterIntake;
          _pendingDelta = 0;
        });
        if (popAfter) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        widget.onAddWater(-_pendingDelta);
        setState(() => _pendingDelta = 0);
        CustomToast.show(
          context,
          'Gagal menyimpan: ${e.toString()}',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showReduceSheet() {
    _customFocusNode.unfocus();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final surfaceColor = isDark ? darkSurface : lightSurface;
    final hairline =
        isDark ? const Color(0xFF2E2A36) : const Color(0xFFEAE6F0);

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: hairline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Koreksi Asupan Air',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kurangi jumlah yang sudah tercatat',
                  style: TextStyle(fontSize: 13, color: textSecondary),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [250, 500, 1000].map((amount) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: amount != 1000 ? 10 : 0),
                        child: _buildReduceChip(
                          amount: amount,
                          isDark: isDark,
                          hairline: hairline,
                          textPrimary: textPrimary,
                          onTap: () {
                            Navigator.pop(context);
                            setState(() => _pendingDelta -= amount);
                            widget.onAddWater(-amount);
                          },
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReduceChip({
    required int amount,
    required bool isDark,
    required Color hairline,
    required Color textPrimary,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isDark ? darkBackground : const Color(0xFFF6F5FA),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border.all(color: hairline),
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(
            '−$amount ml',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final surface = isDark ? darkSurface : lightSurface;
    final hairline =
        isDark ? const Color(0xFF2E2A36) : const Color(0xFFEAE6F0);
    final remainingMl =
        (widget.goalIntake - _displayIntake).clamp(0, widget.goalIntake);
    final percent = (_progress * 100).round();
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final canLeave = await _onWillPop();
        if (canLeave && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          title: Text(
            'Catatan Asupan Air',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 17,
              color: textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,
          actions: [
            TextButton(
              onPressed: _isSaving ? null : _showReduceSheet,
              child: Text(
                'Koreksi',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _isSaving ? textSecondary : _brandAccent,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: textPrimary,
              size: 19,
            ),
            onPressed: _isSaving
                ? null
                : () async {
                    final canLeave = await _onWillPop();
                    if (canLeave && mounted) Navigator.pop(context);
                  },
          ),
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => _customFocusNode.unfocus(),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(20, 12, 20, bottomSafe + 96),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Clean Unified Hydration Summary Card
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: AppPalette.buttonGradient,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'HIDRASI HARI INI',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.80),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                                if (_hasPendingChanges)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.20),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      _pendingDelta > 0
                                          ? '+$_pendingDelta ml belum disimpan'
                                          : '$_pendingDelta ml belum disimpan',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '$_displayIntake',
                                  style: const TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: -1.5,
                                    height: 1.0,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '/ ${widget.goalIntake} ml',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.82),
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: _progress,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.22),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                                minHeight: 7,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '$percent% tercapai',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  remainingMl == 0
                                      ? 'Target tercapai'
                                      : 'Sisa $remainingMl ml',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // 2. Tambah Asupan: Bar Jumlah Khusus di atas + 250 / 500 / 1000 horizontal
                      Text(
                        'Tambah Asupan',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Inline Custom Input Bar (langsung ketik, aman dari keyboard)
                      RepaintBoundary(
                        child: _buildCustomInputBar(
                          isDark: isDark,
                          surface: surface,
                          hairline: hairline,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 3 Pilihan Cepat Horizontal: 250 ml, 500 ml, 1000 ml
                      RepaintBoundary(
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildHorizontalWaterOption(
                                iconAsset: 'assets/icons/glass.svg',
                                iconHeight: 28,
                                amountLabel: '+250 ml',
                                caption: 'Gelas',
                                amount: 250,
                                surface: surface,
                                hairline: hairline,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildHorizontalWaterOption(
                                iconAsset: 'assets/icons/medium_bottle.svg',
                                iconHeight: 34,
                                amountLabel: '+500 ml',
                                caption: 'Sedang',
                                amount: 500,
                                surface: surface,
                                hairline: hairline,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildHorizontalWaterOption(
                                iconAsset: 'assets/icons/gallon_water.svg',
                                iconHeight: 36,
                                amountLabel: '+1000 ml',
                                caption: 'Besar',
                                amount: 1000,
                                surface: surface,
                                hairline: hairline,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Floating transparent sticky pill button (tetap di bawah layar, tidak ikut naik saat keyboard muncul)
            Positioned(
              left: 20,
              right: 20,
              bottom: bottomSafe + 16,
              child: _buildStickyPillButton(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomInputBar({
    required bool isDark,
    required Color surface,
    required Color hairline,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.water_drop_outlined,
            size: 19,
            color: AppPalette.sky,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _customController,
              focusNode: _customFocusNode,
              enabled: !_isSaving,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              onSubmitted: (_) => _submitCustomWater(),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                hintText: 'Jumlah khusus (ml)',
                hintStyle: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  color: textSecondary,
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _customController,
            builder: (context, value, _) {
              final amount = int.tryParse(value.text.trim()) ?? 0;
              final canAdd = amount > 0 && !_isSaving;
              return Material(
                color: canAdd
                    ? _brandAccent
                    : (isDark
                        ? const Color(0xFF2E2A36)
                        : const Color(0xFFF0EDF4)),
                borderRadius: BorderRadius.circular(99),
                child: InkWell(
                  onTap: canAdd ? _submitCustomWater : null,
                  borderRadius: BorderRadius.circular(99),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text(
                      'Tambah',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: canAdd ? Colors.white : textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalWaterOption({
    required String iconAsset,
    required double iconHeight,
    required String amountLabel,
    required String caption,
    required int amount,
    required Color surface,
    required Color hairline,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _isSaving
            ? null
            : () {
                _customFocusNode.unfocus();
                _addWater(amount);
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: hairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 38,
                child: Center(
                  child: SvgPicture.asset(
                    iconAsset,
                    height: iconHeight,
                    colorFilter: const ColorFilter.mode(
                      AppPalette.sky,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                amountLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                  letterSpacing: -0.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textSecondary,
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
        style: ElevatedButton.styleFrom(
          backgroundColor: _brandAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const StadiumBorder(),
        ),
        onPressed: _isSaving ? null : _save,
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
                'Simpan Catatan Air',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  letterSpacing: -0.2,
                ),
              ),
      ),
    );
  }
}
