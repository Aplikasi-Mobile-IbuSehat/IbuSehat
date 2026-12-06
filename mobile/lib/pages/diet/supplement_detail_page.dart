import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:mobile/models/supplement.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/services/supplement_reminder_service.dart';

class SupplementDetailPage extends StatefulWidget {
  final Supplement supplement;
  final bool isManual;

  const SupplementDetailPage({
    super.key,
    required this.supplement,
    this.isManual = false,
  });

  @override
  State<SupplementDetailPage> createState() => _SupplementDetailPageState();
}

class _SupplementDetailPageState extends State<SupplementDetailPage> {
  static const Color _brandAccent = AppPalette.rose;

  TimeOfDay? _selectedTime;

  @override
  void initState() {
    super.initState();
    _selectedTime = widget.supplement.reminderTime;
  }

  void _save() {
    final finalSupplement = widget.supplement.copyWith(
      reminderTime: _selectedTime,
      clearReminderTime: _selectedTime == null,
    );
    Navigator.pop(context, finalSupplement);
  }

  void _showTimePickerSheet(
    bool isDark,
    Color surface,
    Color textPrimary,
    Color hairline,
  ) {
    final tempTime = _selectedTime ?? TimeOfDay.now();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        int tempHour = tempTime.hour;
        int tempMinute = tempTime.minute;
        final hourController =
            FixedExtentScrollController(initialItem: tempHour);
        final minuteController =
            FixedExtentScrollController(initialItem: tempMinute);

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: hairline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'Batal',
                            style: TextStyle(
                              color: isDark
                                  ? darkTextSecondary
                                  : lightTextSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Text(
                          'Atur Pengingat',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await SupplementReminderService.instance
                                .checkAndPromptPermission(context);
                            if (mounted) {
                              setState(() {
                                _selectedTime = TimeOfDay(
                                  hour: tempHour,
                                  minute: tempMinute,
                                );
                              });
                            }
                          },
                          child: const Text(
                            'Simpan',
                            style: TextStyle(
                              color: _brandAccent,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: hairline),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 180,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          left: 40,
                          right: 40,
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: _brandAccent.withValues(
                                alpha: isDark ? 0.18 : 0.08,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 90,
                              child: ListWheelScrollView.useDelegate(
                                controller: hourController,
                                itemExtent: 48,
                                perspective: 0.004,
                                diameterRatio: 1.4,
                                physics: const FixedExtentScrollPhysics(),
                                onSelectedItemChanged: (v) =>
                                    setModalState(() => tempHour = v),
                                childDelegate: ListWheelChildBuilderDelegate(
                                  childCount: 24,
                                  builder: (ctx, i) {
                                    final isSelected = tempHour == i;
                                    return Center(
                                      child: AnimatedDefaultTextStyle(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        style: TextStyle(
                                          fontSize: isSelected ? 30 : 22,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w400,
                                          color: isSelected
                                              ? _brandAccent
                                              : (isDark
                                                  ? darkTextSecondary
                                                  : Colors.grey.shade400),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                        child: Text(
                                          i.toString().padLeft(2, '0'),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            Text(
                              ':',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                            SizedBox(
                              width: 90,
                              child: ListWheelScrollView.useDelegate(
                                controller: minuteController,
                                itemExtent: 48,
                                perspective: 0.004,
                                diameterRatio: 1.4,
                                physics: const FixedExtentScrollPhysics(),
                                onSelectedItemChanged: (v) =>
                                    setModalState(() => tempMinute = v),
                                childDelegate: ListWheelChildBuilderDelegate(
                                  childCount: 60,
                                  builder: (ctx, i) {
                                    final isSelected = tempMinute == i;
                                    return Center(
                                      child: AnimatedDefaultTextStyle(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        style: TextStyle(
                                          fontSize: isSelected ? 30 : 22,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w400,
                                          color: isSelected
                                              ? _brandAccent
                                              : (isDark
                                                  ? darkTextSecondary
                                                  : Colors.grey.shade400),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                        child: Text(
                                          i.toString().padLeft(2, '0'),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        );
      },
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
    final isLogged = widget.supplement.logId != null &&
        widget.supplement.logId!.isNotEmpty;

    final hasPackaging =
        !widget.isManual && widget.supplement.packaging.trim().isNotEmpty;
    final hasComposition =
        !widget.isManual && widget.supplement.composition.trim().isNotEmpty;
    final hasRules =
        !widget.isManual && widget.supplement.rules.trim().isNotEmpty;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Detail Suplemen',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 19,
            color: textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottomSafe + 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Clean Hero Card (Product Image + Title)
            _buildHeroCard(
              isDark: isDark,
              surface: surface,
              hairline: hairline,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
            const SizedBox(height: 20),

            // 2. Pengingat & Kemasan (Single Inset Grouped Card)
            Text(
              'Jadwal & Kemasan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (!isLogged) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Tambahkan suplemen ke log terlebih dahulu untuk mengatur pengingat.',
                              ),
                              behavior: SnackBarBehavior.floating,
                              duration: Duration(seconds: 3),
                            ),
                          );
                          return;
                        }
                        _showTimePickerSheet(
                          isDark,
                          surface,
                          textPrimary,
                          hairline,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 15,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pengingat Harian',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: textPrimary,
                                    ),
                                  ),
                                  if (!isLogged) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Tersedia setelah ditambahkan ke log',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (isLogged && _selectedTime != null) ...[
                              Text(
                                _selectedTime!.format(context),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _brandAccent,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _selectedTime = null),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: textSecondary,
                                ),
                              ),
                            ] else ...[
                              Text(
                                isLogged ? 'Atur waktu' : 'Terkunci',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: isLogged ? _brandAccent : textSecondary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: textSecondary.withValues(alpha: 0.6),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (hasPackaging) ...[
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 18,
                      endIndent: 18,
                      color: hairline,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 15,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kemasan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              widget.supplement.packaging,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // 3. Informasi Produk (Single Unified Card, clean editorial typography)
            if (hasComposition || hasRules) ...[
              const SizedBox(height: 20),
              Text(
                'Informasi Produk',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasComposition)
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Komposisi',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.supplement.composition,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.55,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (hasComposition && hasRules)
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 18,
                        endIndent: 18,
                        color: hairline,
                      ),
                    if (hasRules)
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Aturan Konsumsi',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.supplement.rules,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.55,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],

          ],
        ),
      ),
    ),
          // Floating transparent sticky pill button (tetap di bawah layar, tidak ikut naik saat keyboard muncul)
          Positioned(
            left: 20,
            right: 20,
            bottom: bottomSafe + 16,
            child: _buildStickyPillButton(isLogged: isLogged),
          ),
        ],
      ),
    );
  }

  Widget _buildStickyPillButton({required bool isLogged}) {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _save,
        style: ElevatedButton.styleFrom(
          backgroundColor: _brandAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const StadiumBorder(),
        ),
        child: Text(
          isLogged ? 'Simpan Perubahan' : 'Tambahkan ke Suplemen Saya',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard({
    required bool isDark,
    required Color surface,
    required Color hairline,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final imageUrl = widget.supplement.imageUrl;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            height: 190,
            decoration: BoxDecoration(
              color: isDark ? darkBackground : const Color(0xFFF6F5FA),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: imageUrl != null && imageUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.contain,
                      alignment: Alignment.center,
                      placeholder: (context, url) => Center(
                        child: Icon(
                          Icons.medication_rounded,
                          size: 44,
                          color: textSecondary.withValues(alpha: 0.4),
                        ),
                      ),
                      errorWidget: (context, url, error) =>
                          _buildImageFallback(textSecondary),
                    )
                  : _buildImageFallback(textSecondary),
            ),
          ),
          const SizedBox(height: 16),
          if (widget.supplement.source.isNotEmpty) ...[
            Text(
              widget.supplement.source,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            widget.supplement.name,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: textPrimary,
              letterSpacing: -0.4,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageFallback(Color textSecondary) {
    return Center(
      child: Icon(
        Icons.medication_rounded,
        size: 64,
        color: textSecondary.withValues(alpha: 0.4),
      ),
    );
  }
}
