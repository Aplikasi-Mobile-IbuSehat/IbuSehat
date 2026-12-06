import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/models/food.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/pages/diet/add_food_page.dart';
import 'package:mobile/pages/diet/food_detail_page.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/repositories/food_log_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/widgets/sync_status_inline_label.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

class DietFoodLogSection extends StatefulWidget {
  const DietFoodLogSection({
    super.key,
    this.maxItems = 10,
    this.onTotalKcalChanged,
  });

  final int maxItems;
  final ValueChanged<double>? onTotalKcalChanged;

  @override
  State<DietFoodLogSection> createState() => DietFoodLogSectionState();
}

class DietFoodLogSectionState extends State<DietFoodLogSection> {
  static const int _previewCount = 3;

  bool _isLoading = true;
  bool _isExpanded = false;
  final List<Food> _foodLog = [];

  @override
  void initState() {
    super.initState();
    FoodLogRepository.instance.changeNotifier.addListener(_onRepoChanged);
    AuthService.instance.userNotifier.addListener(_onRepoChanged);
    _loadLocalAndReconcile();
  }

  @override
  void dispose() {
    FoodLogRepository.instance.changeNotifier.removeListener(_onRepoChanged);
    AuthService.instance.userNotifier.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    unawaited(_reloadLocalOnly());
  }

  Future<int?> _resolveUserId() async {
    final user = await AuthService.instance.currentUser;
    return user?.effectiveId;
  }

  Future<void> _reloadLocalOnly() async {
    final userId = await _resolveUserId();
    if (!mounted) return;
    if (userId == null) {
      setState(() {
        _foodLog.clear();
        _isLoading = false;
      });
      _notifyTotalKcal();
      return;
    }

    final items = await FoodLogRepository.instance.getLogsForDate(userId);
    if (!mounted) return;
    setState(() {
      _foodLog
        ..clear()
        ..addAll(items);
      _isLoading = false;
    });
    _notifyTotalKcal();
  }

  Future<void> _loadLocalAndReconcile({bool forceRefresh = false}) async {
    await _reloadLocalOnly();

    final userId = await _resolveUserId();
    if (userId == null) return;

    if (forceRefresh) {
      await SyncService.instance.syncAll(includeCatalog: false);
    }

    try {
      final token = await AuthService.instance.token;
      if (token == null || token.isEmpty) return;

      final todayStr = FoodLogRepository.formatDate(DateTime.now());
      final response = await http
          .get(
            Uri.parse('${ApiConfig.apiBaseUrl}/food-logs?date=$todayStr'),
            headers: await AuthService.instance.jsonHeadersWithAuth(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final activeId = (await AuthService.instance.currentUser)?.effectiveId;
        if (activeId != userId) return;

        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final data = (json['data'] as List<dynamic>?) ?? const <dynamic>[];
        await FoodLogRepository.instance.upsertServerLogs(userId, data);
        ConnectivityService.instance.reportSuccess();
      }
    } catch (e) {
      if (ConnectivityService.isNetworkOrServerError(e)) {
        unawaited(ConnectivityService.instance.reportFailure());
      }
    }
  }

  Future<void> refresh({bool forceRefresh = false}) =>
      _loadLocalAndReconcile(forceRefresh: forceRefresh);

  Future<void> _handleAddFood() async {
    if (_foodLog.length >= widget.maxItems) {
      CustomToast.show(
        context,
        'Maksimal ${widget.maxItems} makanan per hari. Hapus salah satu dulu.',
        isError: true,
      );
      return;
    }

    final result = await Navigator.push<Food>(
      context,
      MaterialPageRoute(builder: (context) => const AddFoodPage()),
    );
    if (result == null) return;

    final userId = await _resolveUserId();
    if (userId == null) return;

    try {
      await FoodLogRepository.instance.addLog(userId: userId, food: result);
      await _reloadLocalOnly();
      if (mounted) {
        unawaited(context.read<ProgressProvider>().fetchSummary());
      }
      unawaited(SyncService.instance.triggerSync());
    } catch (_) {
      if (mounted) {
        CustomToast.show(context, 'Gagal menyimpan makanan', isError: true);
      }
    }
  }

  void _notifyTotalKcal() {
    final total = _foodLog.fold<double>(0, (sum, item) => sum + item.kcal);
    widget.onTotalKcalChanged?.call(total);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Daftar Makanan', _handleAddFood),
        const SizedBox(height: 12),
        _buildFoodBentoContainer(),
      ],
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onAction) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${_foodLog.length}/${widget.maxItems}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(10),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_rounded,
                  color: AppPalette.rose,
                  size: 18,
                ),
                SizedBox(width: 2),
                Text(
                  'Tambah',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.rose,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFoodBentoContainer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final cardColor = isDark ? darkSurface : lightSurface;
    final border = isDark ? const Color(0xFF2E2A36) : const Color(0xFFEAE6F0);

    if (_isLoading && _foodLog.isEmpty) {
      return _buildFoodSkeleton(
        isDark: isDark,
        cardColor: cardColor,
        border: border,
      );
    }

    if (_foodLog.isEmpty) {
      return _buildEmptyState(
        Icons.restaurant_menu_rounded,
        'Belum ada makanan dicatat hari ini',
      );
    }

    final totalProtein = _foodLog.fold<double>(0, (s, f) => s + f.protein);
    final totalCarbs = _foodLog.fold<double>(0, (s, f) => s + f.carbs);
    final totalFat = _foodLog.fold<double>(0, (s, f) => s + f.fat);
    final hasMore = _foodLog.length > _previewCount;
    final isExpanded = _isExpanded && hasMore;
    final visibleCount = isExpanded
        ? _foodLog.length
        : (hasMore ? _previewCount : _foodLog.length);

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Row(
              children: [
                Expanded(
                  child: _buildMacroMetric(
                    label: 'Protein',
                    value: '${totalProtein.toStringAsFixed(0)} g',
                    dotColor: const Color(0xFF7C3AED),
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  ),
                ),
                Container(width: 1, height: 24, color: border),
                Expanded(
                  child: _buildMacroMetric(
                    label: 'Karbo',
                    value: '${totalCarbs.toStringAsFixed(0)} g',
                    dotColor: const Color(0xFF2C7BE5),
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  ),
                ),
                Container(width: 1, height: 24, color: border),
                Expanded(
                  child: _buildMacroMetric(
                    label: 'Lemak',
                    value: '${totalFat.toStringAsFixed(0)} g',
                    dotColor: const Color(0xFFD97706),
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: border),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: visibleCount,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                indent: 68,
                endIndent: 16,
                color: border,
              ),
              itemBuilder: (context, index) {
                final Food food = _foodLog[index];
                final accent = _getFoodColor(food);
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showItemOptionsSheet(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color:
                                  accent.withValues(alpha: isDark ? 0.18 : 0.10),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              _getFoodIcon(food),
                              color: accent,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: 20,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      food.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                        height: 1.2,
                                        color: textPrimary,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                SizedBox(
                                  height: 18,
                                  child: Row(
                                    children: [
                                      Text(
                                        '${food.weight.toStringAsFixed(0)} g',
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 12.5,
                                          height: 1.2,
                                          fontWeight: FontWeight.w400,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      SyncStatusInlineLabel(
                                        status: food.syncStatus,
                                        textSecondary: textSecondary,
                                        fontSize: 12.0,
                                        onRetry: food.localId == null
                                            ? null
                                            : () {
                                                SyncService.instance
                                                    .retryLogItem(
                                                  table: 'food_logs_local',
                                                  localId: food.localId!,
                                                );
                                              },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${food.kcal.toStringAsFixed(0)} kkal',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: textSecondary.withValues(alpha: 0.6),
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (hasMore) ...[
            Divider(height: 1, thickness: 1, color: border),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    _isExpanded = !_isExpanded;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isExpanded
                            ? 'Tampilkan Lebih Sedikit'
                            : 'Tampilkan Semua',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppPalette.rose,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppPalette.rose,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMacroMetric({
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
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildFoodSkeleton({
    required bool isDark,
    required Color cardColor,
    required Color border,
  }) {
    final shimmerBase =
        isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEEEEEE);
    final shimmerHighlight =
        isDark ? const Color(0xFF3A3A3A) : const Color(0xFFFFFFFF);
    final blockColor =
        isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE5E5EA);

    return Skeletonizer(
      enabled: true,
      effect: ShimmerEffect(
        baseColor: shimmerBase,
        highlightColor: shimmerHighlight,
        duration: const Duration(milliseconds: 1200),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: 3,
          separatorBuilder: (_, _) => Divider(
            height: 1,
            thickness: 1,
            indent: 68,
            endIndent: 16,
            color: border,
          ),
          itemBuilder: (_, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: blockColor,
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 14,
                        width: 130,
                        decoration: BoxDecoration(
                          color: blockColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 11,
                        width: 56,
                        decoration: BoxDecoration(
                          color: blockColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 14,
                  width: 52,
                  decoration: BoxDecoration(
                    color: blockColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showItemOptionsSheet(int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? darkSurface : lightSurface;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final border = isDark ? darkBorder : lightBorder;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _foodLog[index].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 18),
                if (_foodLog[index].syncStatus == SyncStatus.failed &&
                    _foodLog[index].localId != null) ...[
                  _buildBottomSheetOption(
                    icon: Icons.refresh_rounded,
                    title: 'Coba Sinkronkan Ulang',
                    color: AppPalette.rose,
                    onTap: () {
                      final localId = _foodLog[index].localId!;
                      Navigator.pop(sheetCtx);
                      unawaited(
                        SyncService.instance.retryLogItem(
                          table: 'food_logs_local',
                          localId: localId,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                _buildBottomSheetOption(
                  icon: Icons.edit_rounded,
                  title: 'Edit Porsi & Berat',
                  color: textPrimary,
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    final original = _foodLog[index];
                    final updated = await Navigator.push<Food>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => FoodDetailPage(food: original),
                      ),
                    );
                    if (updated == null) return;
                    final userId = await _resolveUserId();
                    final localId = original.localId;
                    if (userId == null || localId == null) return;

                    await FoodLogRepository.instance.updateLog(
                      userId: userId,
                      localId: localId,
                      updated: updated,
                    );
                    await _reloadLocalOnly();
                    if (mounted) {
                      unawaited(context.read<ProgressProvider>().fetchSummary());
                    }
                    unawaited(SyncService.instance.triggerSync());
                  },
                ),
                const SizedBox(height: 10),
                _buildBottomSheetOption(
                  icon: Icons.delete_outline_rounded,
                  title: 'Hapus dari Catatan',
                  color: Colors.red,
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    final original = _foodLog[index];
                    final userId = await _resolveUserId();
                    final localId = original.localId;
                    if (userId == null || localId == null) return;

                    await FoodLogRepository.instance.deleteLog(
                      userId: userId,
                      localId: localId,
                    );
                    await _reloadLocalOnly();
                    if (mounted) {
                      unawaited(context.read<ProgressProvider>().fetchSummary());
                    }
                    unawaited(SyncService.instance.triggerSync());
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetOption({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(IconData icon, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? const Color(0xFF2E2A36) : const Color(0xFFEAE6F0);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isDark ? darkSurface : lightSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: Colors.grey.shade400),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? darkTextSecondary : lightTextSecondary,
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getFoodIcon(Food food) {
    final category = (food.category ?? '').toLowerCase();
    if (category.contains('buah')) return Icons.apple_rounded;
    if (category.contains('sayur')) return Icons.eco_rounded;
    if (category.contains('kacang')) return Icons.spa_rounded;
    if (category.contains('susu')) return Icons.local_drink_rounded;
    if (category.contains('olahan')) return Icons.restaurant_rounded;
    return Icons.restaurant;
  }

  Color _getFoodColor(Food food) {
    final category = (food.category ?? '').toLowerCase();
    if (category.contains('buah')) return const Color(0xFFD64545);
    if (category.contains('sayur')) return const Color(0xFF22A45D);
    if (category.contains('kacang')) return const Color(0xFFD08700);
    if (category.contains('susu')) return const Color(0xFF1479C9);
    if (category.contains('olahan')) return const Color(0xFF8B5CF6);
    return const Color(0xFF8B5CF6);
  }
}
