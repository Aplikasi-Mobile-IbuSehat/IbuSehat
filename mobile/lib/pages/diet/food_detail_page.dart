import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile/models/food.dart';
import 'package:mobile/theme/app_colors.dart';

class FoodDetailPage extends StatefulWidget {
  final Food food;

  const FoodDetailPage({super.key, required this.food});

  @override
  State<FoodDetailPage> createState() => _FoodDetailPageState();
}

class _FoodDetailPageState extends State<FoodDetailPage> {
  static const Color _brandAccent = AppPalette.rose;

  final ValueNotifier<int> _servingNotifier = ValueNotifier<int>(1);
  late final ValueNotifier<double> _weightNotifier;
  final TextEditingController _weightController = TextEditingController();
  final FocusNode _weightFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _weightNotifier = ValueNotifier<double>(widget.food.weight);
    _weightController.text = widget.food.weight.toStringAsFixed(0);
  }

  @override
  void dispose() {
    _servingNotifier.dispose();
    _weightNotifier.dispose();
    _weightController.dispose();
    _weightFocusNode.dispose();
    super.dispose();
  }

  double get _totalWeight => _weightNotifier.value * _servingNotifier.value;
  double _scaleMetric(double baseValue, double totalWeight) =>
      widget.food.weight > 0 ? (baseValue / widget.food.weight) * totalWeight : 0;

  static const Map<String, String> _categoryEmoji = {
    'Buah-buahan': '🍎',
    'Sayuran Segar': '🥦',
    'Kacang & Biji': '🥜',
    'Susu Segar': '🥛',
    'Olahan Sederhana': '🍳',
    'Lainnya': '🌿',
  };

  String _emojiForFood(Food food) =>
      food.category != null ? (_categoryEmoji[food.category] ?? '🍽️') : '🍽️';

  void _incrementServing() {
    _servingNotifier.value = _servingNotifier.value + 1;
  }

  void _decrementServing() {
    if (_servingNotifier.value > 1) {
      _servingNotifier.value = _servingNotifier.value - 1;
    }
  }

  void _saveFood() {
    _weightFocusNode.unfocus();
    final totalW = _totalWeight;
    final scaled = widget.food.copyWith(
      weight: totalW,
      kcal: _scaleMetric(widget.food.kcal, totalW),
      protein: _scaleMetric(widget.food.protein, totalW),
      carbs: _scaleMetric(widget.food.carbs, totalW),
      fat: _scaleMetric(widget.food.fat, totalW),
    );
    Navigator.pop(context, scaled);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final surface = isDark ? darkSurface : lightSurface;
    final hairline =
        isDark ? const Color(0xFF2E2A36) : const Color(0xFFEAE6F0);

    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 19,
            color: textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Detail Makanan',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _weightFocusNode.unfocus(),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(20, 12, 20, bottomSafe + 96),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Food Identity Card (Clean & calm, zero pill spam)
                    RepaintBoundary(
                      child: _buildHeroCard(
                        isDark: isDark,
                        surface: surface,
                        hairline: hairline,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 2. Atur Porsi & Berat (Single Inset Grouped Card)
                    Text(
                      'Porsi & Berat',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    RepaintBoundary(
                      child: _buildPortionCard(
                        isDark: isDark,
                        surface: surface,
                        hairline: hairline,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 3. Ringkasan Nilai Gizi (Single Unified Card, reactive only here)
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([
                          _servingNotifier,
                          _weightNotifier,
                        ]),
                        builder: (context, _) {
                          final totalW = _totalWeight;
                          return _buildNutritionSection(
                            totalWeight: totalW,
                            kcal: _scaleMetric(widget.food.kcal, totalW),
                            protein: _scaleMetric(widget.food.protein, totalW),
                            carbs: _scaleMetric(widget.food.carbs, totalW),
                            fat: _scaleMetric(widget.food.fat, totalW),
                            surface: surface,
                            hairline: hairline,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          );
                        },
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
    );
  }

  Widget _buildStickyPillButton() {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _saveFood,
        style: ElevatedButton.styleFrom(
          backgroundColor: _brandAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const StadiumBorder(),
        ),
        child: const Text(
          'Simpan ke Catatan Makanan',
          style: TextStyle(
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
    final categoryText = widget.food.category;
    final basisText =
        '${widget.food.kcal.toStringAsFixed(0)} kkal per ${widget.food.weight.toStringAsFixed(0)} g';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: isDark ? darkBackground : const Color(0xFFF6F5FA),
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: Text(
              _emojiForFood(widget.food),
              style: const TextStyle(fontSize: 30),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (categoryText != null && categoryText.isNotEmpty) ...[
                  Text(
                    categoryText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  widget.food.name,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                    letterSpacing: -0.4,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Basis $basisText',
                  style: TextStyle(
                    fontSize: 13,
                    color: textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortionCard({
    required bool isDark,
    required Color surface,
    required Color hairline,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final chipBg = isDark ? darkBackground : const Color(0xFFF6F5FA);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: hairline),
      ),
      child: Column(
        children: [
          // Row 1: Jumlah Sajian
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Jumlah Sajian',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textPrimary,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildStepButton(
                      icon: Icons.remove_rounded,
                      onTap: _decrementServing,
                      bgColor: chipBg,
                      iconColor: textPrimary,
                    ),
                    SizedBox(
                      width: 44,
                      child: Center(
                        child: ValueListenableBuilder<int>(
                          valueListenable: _servingNotifier,
                          builder: (context, serving, _) {
                            return Text(
                              '$serving',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    _buildStepButton(
                      icon: Icons.add_rounded,
                      onTap: _incrementServing,
                      bgColor: _brandAccent.withValues(alpha: isDark ? 0.22 : 0.12),
                      iconColor: _brandAccent,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, indent: 18, endIndent: 18, color: hairline),
          // Row 2: Berat per Sajian (Clean inline input, tanpa kotak kaku)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _weightFocusNode.requestFocus(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Berat per Sajian',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: textPrimary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _weightController,
                          focusNode: _weightFocusNode,
                          textAlign: TextAlign.right,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: _brandAccent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          onChanged: (val) {
                            _weightNotifier.value =
                                double.tryParse(val) ?? widget.food.weight;
                          },
                          decoration: InputDecoration(
                            hintText: '0',
                            hintStyle: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: textSecondary.withValues(alpha: 0.5),
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'gram',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color bgColor,
    required Color iconColor,
  }) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildNutritionSection({
    required double totalWeight,
    required double kcal,
    required double protein,
    required double carbs,
    required double fat,
    required Color surface,
    required Color hairline,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Ringkasan Nilai Gizi',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
            Text(
              'Total ${totalWeight.toStringAsFixed(0)} g',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: hairline),
          ),
          child: Column(
            children: [
              // Total Kalori
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'Energi',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          kcal.toStringAsFixed(0),
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            letterSpacing: -1.0,
                            height: 1.0,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'kkal',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: hairline),
              // 3-Column Macro Summary (Clean typographic strip, zero rainbow boxes)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildMacroColumn(
                        label: 'Protein',
                        value: '${protein.toStringAsFixed(1)} g',
                        dotColor: const Color(0xFF7C3AED),
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                    Container(width: 1, height: 28, color: hairline),
                    Expanded(
                      child: _buildMacroColumn(
                        label: 'Karbo',
                        value: '${carbs.toStringAsFixed(1)} g',
                        dotColor: const Color(0xFF2C7BE5),
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                    Container(width: 1, height: 28, color: hairline),
                    Expanded(
                      child: _buildMacroColumn(
                        label: 'Lemak',
                        value: '${fat.toStringAsFixed(1)} g',
                        dotColor: const Color(0xFFD97706),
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
      ],
    );
  }

  Widget _buildMacroColumn({
    required String label,
    required String value,
    required Color dotColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
