import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/models/water_intake_model.dart';
import 'package:mobile/pages/diet/water_intake_page.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/repositories/water_intake_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/services/water_intake_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/widgets/sync_status_inline_label.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

class DietWaterIntakeSection extends StatefulWidget {
  const DietWaterIntakeSection({super.key});

  @override
  State<DietWaterIntakeSection> createState() => DietWaterIntakeSectionState();
}

class DietWaterIntakeSectionState extends State<DietWaterIntakeSection> {
  final _service = WaterIntakeService.instance;

  WaterIntakeModel? _data;
  SyncStatus _syncStatus = SyncStatus.synced;
  bool _isLoading = true;
  bool _isQuickAdding = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WaterIntakeRepository.instance.changeNotifier.addListener(_onRepoChanged);
    AuthService.instance.userNotifier.addListener(_onRepoChanged);
    _data = _service.getCachedSync();
    if (_data != null) {
      _isLoading = false;
    }
    _fetchData();
  }

  @override
  void dispose() {
    WaterIntakeRepository.instance.changeNotifier
        .removeListener(_onRepoChanged);
    AuthService.instance.userNotifier.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    unawaited(_fetchData());
  }

  Future<void> refresh({bool forceRefresh = false}) =>
      _fetchData(forceRefresh: forceRefresh);

  Future<void> _fetchData({bool forceRefresh = false}) async {
    if (mounted) {
      setState(() {
        _isLoading = _data == null;
        _error = null;
      });
    }
    try {
      final data = await _service.getWaterIntake(forceRefresh: forceRefresh);
      final userId = (await AuthService.instance.currentUser)?.effectiveId;
      final syncStatus = userId == null
          ? SyncStatus.synced
          : await WaterIntakeRepository.instance.getDateSyncStatus(userId);
      if (mounted) {
        setState(() {
          _data = data;
          _syncStatus = syncStatus;
          _error = null;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        // Offline-First: jika _data sudah pernah dimuat, tetap tampilkan _data tanpa error
        if (_data == null) {
          _error = e.toString();
        }
      });
    }
  }

  Future<void> _quickAdd250Ml() async {
    if (_isQuickAdding || _data == null) return;
    setState(() => _isQuickAdding = true);
    final previous = _data!;
    setState(() {
      _data = previous.copyWith(waterIntake: previous.waterIntake + 250);
    });
    try {
      final updated = await _service.addWaterIntake(250);
      if (mounted) {
        setState(() => _data = updated);
        context.read<ProgressProvider>().fetchSummary(forceRefresh: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _data = previous);
        CustomToast.show(context, 'Gagal menambah asupan air', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isQuickAdding = false);
    }
  }

  Future<void> _openWaterIntakePage() async {
    if (_data == null) return;
    final currentIntake = _data!.waterIntake;
    final goalIntake = _data!.goalIntake;
    final progressProvider = context.read<ProgressProvider>();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WaterIntakePage(
          currentIntake: currentIntake,
          goalIntake: goalIntake,
          onAddWater: (amount) {
            if (mounted && _data != null) {
              setState(() {
                _data = _data!.copyWith(
                  waterIntake: (_data!.waterIntake + amount).clamp(0, 99999),
                );
              });
            }
          },
        ),
      ),
    );

    await _fetchData();
    if (mounted) progressProvider.fetchSummary(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? darkTextPrimary : lightTextPrimary;
    final surfaceColor = isDark ? darkSurface : lightSurface;
    final borderColor =
        isDark ? const Color(0xFF2E2A36) : const Color(0xFFEAE6F0);
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'Asupan Air',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: titleColor,
                letterSpacing: -0.3,
              ),
            ),
            if (_data != null)
              InkWell(
                onTap: _openWaterIntakePage,
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Atur',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppPalette.rose,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppPalette.rose,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoading && _data == null)
          _buildSkeleton(
            isDark: isDark,
            cardColor: surfaceColor,
            border: borderColor,
          )
        else if (_error != null && _data == null)
          ValueListenableBuilder<bool>(
            valueListenable: ConnectivityService.instance.isOfflineNotifier,
            builder: (context, isOffline, _) {
              // Jika global offline banner aktif, jangan tampilkan tombol Retry duplikat per section
              if (isOffline) {
                return _buildOfflineEmptyBento(
                  surfaceColor,
                  borderColor,
                  textSecondary,
                );
              }
              return _buildError(surfaceColor, borderColor);
            },
          )
        else if (_data != null)
          _buildWaterCard(
            context,
            isDark: isDark,
            titleColor: titleColor,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            textSecondary: textSecondary,
          ),
      ],
    );
  }

  Widget _buildWaterCard(
    BuildContext context, {
    required bool isDark,
    required Color titleColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color textSecondary,
  }) {
    final currentIntake = _data!.waterIntake;
    final goalIntake = _data!.goalIntake;
    final progress = (currentIntake / goalIntake).clamp(0.0, 1.0);
    final percent = (progress * 100).round();
    const accent = AppPalette.sky;
    final trackColor =
        isDark ? const Color(0xFF2E2A36) : const Color(0xFFF0EDF4);

    return Material(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: _openWaterIntakePage,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppPalette.sky,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SvgPicture.asset(
                      'assets/icons/water_glass.svg',
                      colorFilter: const ColorFilter.mode(
                        Colors.white,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$currentIntake',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 24,
                                color: titleColor,
                                letterSpacing: -0.8,
                                height: 1.0,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '/ $goalIntake ml',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 18,
                          child: Row(
                            children: [
                              Text(
                                '$percent% dari target harian',
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 12,
                                  height: 1.2,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              SyncStatusInlineLabel(
                                status: _syncStatus,
                                textSecondary: textSecondary,
                                fontSize: 12.0,
                                onRetry: () {
                                  SyncService.instance.retryWaterForDate();
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
                    borderRadius: BorderRadius.circular(99),
                    child: InkWell(
                      onTap: _isQuickAdding ? null : _quickAdd250Ml,
                      borderRadius: BorderRadius.circular(99),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: _isQuickAdding
                                  ? accent.withValues(alpha: 0.45)
                                  : accent,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '250 ml',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _isQuickAdding
                                    ? accent.withValues(alpha: 0.45)
                                    : accent,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: trackColor,
                  valueColor: const AlwaysStoppedAnimation<Color>(accent),
                  minHeight: 6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeleton({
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
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: blockColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 20,
                        width: 110,
                        decoration: BoxDecoration(
                          color: blockColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 12,
                        width: 90,
                        decoration: BoxDecoration(
                          color: blockColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 32,
                  width: 78,
                  decoration: BoxDecoration(
                    color: blockColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              height: 6,
              width: double.infinity,
              decoration: BoxDecoration(
                color: blockColor,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineEmptyBento(
    Color surfaceColor,
    Color borderColor,
    Color textSecondary,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(Icons.water_drop_outlined, color: textSecondary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Data asupan air akan dimuat otomatis saat kembali terhubung.',
              style: TextStyle(fontSize: 13, color: textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(Color surfaceColor, Color borderColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.redAccent,
            size: 28,
          ),
          const SizedBox(height: 6),
          Text(
            'Gagal memuat bagian asupan air',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          TextButton(
            onPressed: () => refresh(forceRefresh: true),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
