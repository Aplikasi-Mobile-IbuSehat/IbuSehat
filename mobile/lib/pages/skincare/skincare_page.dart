import 'package:flutter/material.dart';
import 'package:mobile/pages/skincare/skincare_detail_page.dart';
import 'package:mobile/theme/app_colors.dart';

class SkincarePage extends StatefulWidget {
  const SkincarePage({super.key});

  @override
  State<SkincarePage> createState() => _SkincarePageState();
}

class _SkincarePageState extends State<SkincarePage> {
  bool _isNormalDelivery = true;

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
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Skincare',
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
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.only(top: 10, bottom: bottomSafe + 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTypeSelector(
              surface: surface,
              cardBorder: cardBorder,
              textSecondary: textSecondary,
            ),
            const SizedBox(height: 18),
            _buildHeroSection(surface: surface, cardBorder: cardBorder),
            const SizedBox(height: 28),
            _buildSectionTitle('Masalah Kulit', textPrimary),
            const SizedBox(height: 12),
            _buildSkinProblemsHorizontal(
              surface: surface,
              cardBorder: cardBorder,
            ),
            const SizedBox(height: 28),
            _buildSectionTitle('Rutinitas Singkat', textPrimary),
            const SizedBox(height: 12),
            _buildQuickRoutineCard(
              isDark: isDark,
              surface: surface,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
            const SizedBox(height: 28),
            _buildSectionTitle('Kandungan Aman', textPrimary),
            const SizedBox(height: 12),
            _buildSafeIngredientsSection(
              surface: surface,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
            const SizedBox(height: 28),
            _buildSectionTitle('Tips Singkat', textPrimary),
            const SizedBox(height: 12),
            _buildQuickTipsFooter(
              surface: surface,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeSelector({
    required Color surface,
    required Color cardBorder,
    required Color textSecondary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        height: 46,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cardBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildTypeButton(
                title: 'Lahir Normal',
                isActive: _isNormalDelivery,
                textSecondary: textSecondary,
                onTap: () => setState(() => _isNormalDelivery = true),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _buildTypeButton(
                title: 'Lahir Sesar',
                isActive: !_isNormalDelivery,
                textSecondary: textSecondary,
                onTap: () => setState(() => _isNormalDelivery = false),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeButton({
    required String title,
    required bool isActive,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: isActive ? AppPalette.buttonGradient : null,
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
            color: isActive ? Colors.white : textSecondary,
            letterSpacing: -0.1,
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection({
    required Color surface,
    required Color cardBorder,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        height: 176,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                _isNormalDelivery
                    ? 'assets/images/skincare/hero_section_normal.webp'
                    : 'assets/images/skincare/hero_section_sesar.webp',
                fit: BoxFit.cover,
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.black.withValues(alpha: 0.68),
                      Colors.black.withValues(alpha: 0.18),
                    ],
                  ),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'PANDUAN PASCA MELAHIRKAN',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isNormalDelivery
                          ? 'Pemulihan Kilau'
                          : 'Perawatan Pasca Sesar',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 210,
                      child: Text(
                        _isNormalDelivery
                            ? 'Kembalikan kesehatan kulitmu setelah momen istimewa.'
                            : 'Fokus pada penyembuhan luka dan kesehatan kulit di area operasi.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.90),
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: textColor,
          letterSpacing: -0.3,
        ),
      ),
    );
  }

  Widget _buildSkinProblemsHorizontal({
    required Color surface,
    required Color cardBorder,
  }) {
    final sections = _isNormalDelivery ? _normalSections() : _sesarSections();
    final problems = sections
        .where(
          (s) =>
              s['title'] != 'Rutinitas Perawatan Harian' &&
              s['title'] != 'Rutinitas Perawatan Harian (Sesar)',
        )
        .toList();

    return SizedBox(
      height: 152,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: problems.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final problem = problems[index];
          final color = problem['color'] as Color;
          final title = problem['title'] as String;

          return GestureDetector(
            onTap: () {
              final content = problem['contentData'] as Map<String, dynamic>;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SkincareDetailPage(
                    title: title,
                    overview: content['overview'] as String,
                    recommendations:
                        (content['recommendations'] as List).cast<ItemDetail>(),
                    avoid: (content['avoid'] as List).cast<String>(),
                    tips: content['tips'] as String,
                    themeColor: color,
                    imagePath: problem['image'] as String,
                  ),
                ),
              );
            },
            child: Container(
              width: 224,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: cardBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      problem['image'] as String,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: color,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.78),
                          ],
                          stops: const [0.42, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 14,
                    left: 16,
                    right: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.15,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Lihat panduan',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickRoutineCard({
    required bool isDark,
    required Color surface,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final morningNumberColor =
        isDark ? AppPalette.amber : AppPalette.amberDeep;
    final nightNumberColor = isDark ? AppPalette.purple : AppPalette.lavender;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: cardBorder),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildRoutineGroupHeader(
                      icon: Icons.wb_sunny_rounded,
                      badgeColor: AppPalette.amber,
                      title: 'Pagi',
                      textPrimary: textPrimary,
                    ),
                    const SizedBox(height: 14),
                    _buildRoutineStep(
                      '1',
                      'Bersihkan',
                      'Gentle cleanser',
                      morningNumberColor,
                      textPrimary,
                      textSecondary,
                    ),
                    _buildRoutineStep(
                      '2',
                      'Hidrasi',
                      'Hyaluronic Acid',
                      morningNumberColor,
                      textPrimary,
                      textSecondary,
                    ),
                    _buildRoutineStep(
                      '3',
                      'Proteksi',
                      'Sunscreen',
                      morningNumberColor,
                      textPrimary,
                      textSecondary,
                      isLast: true,
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                color: cardBorder,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildRoutineGroupHeader(
                      icon: Icons.nightlight_round,
                      badgeColor: AppPalette.purple,
                      title: 'Malam',
                      textPrimary: textPrimary,
                    ),
                    const SizedBox(height: 14),
                    _buildRoutineStep(
                      '1',
                      'Bersihkan',
                      'Double cleanse',
                      nightNumberColor,
                      textPrimary,
                      textSecondary,
                    ),
                    _buildRoutineStep(
                      '2',
                      'Nutrisi',
                      'Serum & Night cream',
                      nightNumberColor,
                      textPrimary,
                      textSecondary,
                    ),
                    _buildRoutineStep(
                      '3',
                      'Hidrasi',
                      'Moisturizer',
                      nightNumberColor,
                      textPrimary,
                      textSecondary,
                      isLast: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoutineGroupHeader({
    required IconData icon,
    required Color badgeColor,
    required String title,
    required Color textPrimary,
  }) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: Colors.white),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildRoutineStep(
    String num,
    String title,
    String subtitle,
    Color numberColor,
    Color textPrimary,
    Color textSecondary, {
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            child: Text(
              num,
              style: TextStyle(
                color: numberColor,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                height: 1.35,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: textSecondary,
                    fontSize: 11.5,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSafeIngredientsSection({
    required Color surface,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    const ingredients = [
      (
        name: 'Vitamin C',
        benefit: 'Mencerahkan kulit',
        color: AppPalette.orange,
      ),
      (
        name: 'Hyaluronic',
        benefit: 'Hidrasi ekstra',
        color: AppPalette.sky,
      ),
      (
        name: 'Niacinamide',
        benefit: 'Kontrol minyak',
        color: AppPalette.green,
      ),
      (
        name: 'Ceramides',
        benefit: 'Jaga skin barrier',
        color: AppPalette.purple,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.15,
        ),
        itemCount: ingredients.length,
        itemBuilder: (context, index) {
          final item = ingredients[index];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: item.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  item.benefit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickTipsFooter({
    required Color surface,
    required Color cardBorder,
    required Color textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _buildTipItem(
              icon: Icons.water_drop_rounded,
              badgeColor: AppPalette.sky,
              text:
                  'Minum minimal 2.5–3 Liter air per hari untuk hidrasi kulit dari dalam.',
              textPrimary: textPrimary,
            ),
            Divider(
              height: 1,
              thickness: 1,
              indent: 64,
              endIndent: 16,
              color: cardBorder,
            ),
            _buildTipItem(
              icon: Icons.spa_rounded,
              badgeColor: AppPalette.rose,
              text:
                  'Gunakan sarung bantal berbahan sutra atau katun lembut untuk kurangi gesekan.',
              textPrimary: textPrimary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTipItem({
    required IconData icon,
    required Color badgeColor,
    required String text,
    required Color textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: textPrimary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _normalSections() => [
    {
      'title': 'Hiperpigmentasi',
      'icon': Icons.brightness_3_rounded,
      'image': 'assets/images/skincare/hiperpigmentasi.webp',
      'color': AppPalette.amber,
      'contentData': {
        'overview': 'Peningkatan melanin akibat perubahan hormon estrogen & progesteron selama kehamilan menyebabkan bercak gelap (melasma/chloasma) di wajah, leher, dan perut.',
        'recommendations': [
          const ItemDetail(title: 'Gunakan Sunscreen SPF 30+', desc: 'Pilih mineral sunscreen berbahan Zinc Oxide atau Titanium Dioxide yang aman untuk ibu menyusui.'),
          const ItemDetail(title: 'Vitamin C Serum', desc: 'Gunakan serum Vitamin C 10-15% di pagi hari untuk membantu mencerahkan noda gelap.'),
          const ItemDetail(title: 'Niacinamide', desc: 'Bahan ini efektif mereduksi produksi melanin. Cocok digunakan pagi dan malam hari.'),
          const ItemDetail(title: 'Azelaic Acid', desc: 'Alternatif aman untuk mencerahkan kulit di masa menyusui. Lebih lembut dibanding bahan pemutih lainnya.'),
        ],
        'avoid': [
          'Hidroquinon — tidak aman untuk ibu menyusui',
          'Retinol/Tretinoin dosis tinggi tanpa konsultasi dokter',
          'Paparan sinar matahari langsung tanpa perlindungan',
        ],
        'tips': 'Hiperpigmentasi pasca melahirkan biasanya membaik sendiri dalam 3-6 bulan. Konsisten menggunakan sunscreen adalah kunci utama.',
      },
    },
    {
      'title': 'Kulit Kering & Dehidrasi',
      'icon': Icons.water_drop_outlined,
      'image': 'assets/images/skincare/kulit_kering.webp',
      'color': AppPalette.sky,
      'contentData': {
        'overview': 'Penurunan kadar hormon estrogen setelah melahirkan mengurangi kemampuan kulit mempertahankan kelembaban, menyebabkan kulit terasa kering dan kusam.',
        'recommendations': [
          const ItemDetail(title: 'Pelembab Hyaluronic Acid', desc: 'Aplikasikan segera setelah mandi saat kulit masih sedikit lembab.'),
          const ItemDetail(title: 'Ceramides', desc: 'Memperkuat skin barrier yang melemah setelah melahirkan.'),
          const ItemDetail(title: 'Minyak Alami', desc: 'Rosehip oil atau Jojoba oil bisa digunakan untuk mengunci kelembaban.'),
          const ItemDetail(title: 'Konsumsi Air Cukup', desc: 'Minum minimal 2,5–3 liter air per hari. Produksi ASI membutuhkan banyak cairan.'),
        ],
        'avoid': [
          'Produk pembersih berbahan SLS yang keras',
          'Air panas saat mandi — gunakan air hangat suam-suam kuku',
          'Alkohol dalam kandungan toner atau serum',
        ],
        'tips': 'Gunakan pelembab saat kulit masih lembab setelah mandi (teknik damp skin) untuk hasil maksimal.',
      },
    },
    {
      'title': 'Jerawat Hormonal',
      'icon': Icons.bubble_chart_rounded,
      'image': 'assets/images/skincare/jerawat_hormonal.webp',
      'color': AppPalette.rose,
      'contentData': {
        'overview': 'Lonjakan hormon androgen setelah melahirkan dapat memicu produksi minyak berlebih, menyebabkan jerawat di area dagu dan pipi.',
        'recommendations': [
          const ItemDetail(title: 'Niacinamide 5-10%', desc: 'Mengontrol produksi sebum dan meminimalkan tampilan pori.'),
          const ItemDetail(title: 'BHA (Salicylic Acid)', desc: 'Dalam konsentrasi rendah (0.5-2%), aman untuk ibu menyusui.'),
          const ItemDetail(title: 'Zinc-based Products', desc: 'Zinc PCA membantu mengontrol minyak dan bersifat antibakteri ringan.'),
        ],
        'avoid': [
          'Memencet jerawat — dapat menyebabkan infeksi and bekas luka',
          'Benzoyl Peroxide dosis tinggi tanpa rekomendasi dokter',
        ],
        'tips': 'Jaga pola makan rendah gula yang dapat memperburuk jerawat hormonal.',
      },
    },
    {
      'title': 'Stretch Marks (Striae)',
      'icon': Icons.linear_scale_rounded,
      'image': 'assets/images/skincare/stretch_marks.webp',
      'color': AppPalette.purple,
      'contentData': {
        'overview': 'Stretch marks terbentuk akibat peregangan kulit yang cepat selama kehamilan. Berwarna merah/ungu di awal, lalu memudar menjadi putih.',
        'recommendations': [
          const ItemDetail(title: 'Centella Asiatica', desc: 'Membantu merangsang produksi kolagen dan mempercepat regenerasi kulit.'),
          const ItemDetail(title: 'Rosehip Oil', desc: 'Kaya Vitamin A alami dan asam lemak omega untuk memudarkan warna.'),
          const ItemDetail(title: 'Shea Butter', desc: 'Melembabkan dan menjaga elastisitas kulit secara intensif.'),
        ],
        'avoid': [
          'Retinol tinggi tanpa konsultasi dokter',
          'Menggosok terlalu keras area stretch marks',
        ],
        'tips': 'Pijat ringan dengan minyak alami selama 5-10 menit dapat meningkatkan sirkulasi dan penyerapan.',
      },
    },
  ];

  List<Map<String, dynamic>> _sesarSections() => [
    {
      'title': 'Perawatan Bekas Luka Sesar',
      'icon': Icons.healing_rounded,
      'image': 'assets/images/skincare/bekas_luka_sesar.webp',
      'color': AppPalette.purple,
      'contentData': {
        'overview': 'Setelah luka operasi menutup sempurna (6-8 minggu), perawatan bekas luka dimulai untuk meminimalkan keloid dan tekstur tidak rata.',
        'recommendations': [
          const ItemDetail(title: 'Silicone Gel / Sheet', desc: 'Metode terbaik secara klinis untuk mengurangi bekas luka parut.'),
          const ItemDetail(title: 'Centella Asiatica Oil', desc: 'Merangsang produksi kolagen normal dan mengurangi inflamasi.'),
          const ItemDetail(title: 'Vitamin E Oil', desc: 'Melembabkan area sekitar bekas luka und mengurangi ketegangan kulit.'),
        ],
        'avoid': [
          'Menggaruk atau mengelupas kerak pada bekas luka',
          'Paparan sinar matahari tanpa perlindungan (mudah hitam)',
        ],
        'tips': 'Pijat bekas luka secara bertahap membantu memecah jaringan fibrosa yang kaku.',
      },
    },
    {
      'title': 'Perawatan Luka Operasi (Fase Awal)',
      'icon': Icons.medical_services_rounded,
      'image': 'assets/images/skincare/bekas_operasi.webp',
      'color': AppPalette.rose,
      'contentData': {
        'overview': 'Luka operasi sesar perlu perawatan ketat pada 6-8 minggu pertama. Kebersihan adalah kunci penyembuhan.',
        'recommendations': [
          const ItemDetail(title: 'Jaga Kebersihan Luka', desc: 'Bersihkan area luka dengan air bersih dan sabun lembut tanpa parfum.'),
          const ItemDetail(title: 'Hindari Air Berlebih', desc: 'Jangan merendam luka di bak mandi pada 2 minggu pertama.'),
          const ItemDetail(title: 'Gunakan Pakaian Katun', desc: 'Pilih pakaian longgar berbahan katun 100% untuk mengurangi gesekan.'),
        ],
        'avoid': [
          'Mengaplikasikan produk apapun ke luka yang belum menutup',
          'Memakai pakaian ketat yang menekan area luka',
        ],
        'tips': 'Gunakan bantal kecil di perut saat batuk untuk mengurangi tekanan pada luka.',
      },
    },
    {
      'title': 'Stretch Marks Pasca Sesar',
      'icon': Icons.linear_scale_rounded,
      'image': 'assets/images/skincare/stretch_marks_sesar.webp',
      'color': AppPalette.green,
      'contentData': {
        'overview': 'Perawatan stretch marks pada ibu sesar sama dengan normal, namun perlu hati-hati di sekitar area luka operasi.',
        'recommendations': [
          const ItemDetail(title: 'Fokus pada Area Aman', desc: 'Perlakukan area paha, pinggul, dan payudara terlebih dahulu.'),
          const ItemDetail(title: 'Centella Body Butter', desc: 'Aplikasikan pada area stretch marks jauh dari luka operasi.'),
        ],
        'avoid': [
          'AHA/BHA di area dekat luka operasi',
          'Tekanan/gosokan keras di area perut dalam 3 bulan pertama',
        ],
        'tips': 'Mulai perawatan area perut hanya setelah luka benar-benar sembuh total.',
      },
    },
  ];
}
