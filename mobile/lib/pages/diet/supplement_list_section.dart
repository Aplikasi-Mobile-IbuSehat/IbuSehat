import 'dart:async';
import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/models/supplement.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/pages/diet/add_supplement_page.dart';
import 'package:mobile/pages/diet/supplement_detail_page.dart';
import 'package:mobile/repositories/supplement_log_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/supplement_reminder_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/widgets/sync_status_inline_label.dart';
import 'package:skeletonizer/skeletonizer.dart';

class DietSupplementListSection extends StatefulWidget {
  const DietSupplementListSection({
    super.key,
    this.maxItems = 5,
  });

  final int maxItems;

  @override
  State<DietSupplementListSection> createState() =>
      DietSupplementListSectionState();
}

class DietSupplementListSectionState extends State<DietSupplementListSection> {
  bool _isLoading = true;
  final List<Supplement> _supplements = [];

  @override
  void initState() {
    super.initState();
    SupplementLogRepository.instance.changeNotifier.addListener(_onRepoChanged);
    AuthService.instance.userNotifier.addListener(_onRepoChanged);
    _loadLocalAndReconcile();
  }

  @override
  void dispose() {
    SupplementLogRepository.instance.changeNotifier
        .removeListener(_onRepoChanged);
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
        _supplements.clear();
        _isLoading = false;
      });
      return;
    }

    final items = await SupplementLogRepository.instance.getLogs(userId);
    if (!mounted) return;
    setState(() {
      _supplements
        ..clear()
        ..addAll(items);
      _isLoading = false;
    });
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

      final response = await http
          .get(
            Uri.parse('${ApiConfig.apiBaseUrl}/supplement-logs'),
            headers: await AuthService.instance.jsonHeadersWithAuth(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final activeId = (await AuthService.instance.currentUser)?.effectiveId;
        if (activeId != userId) return;

        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final data = (json['data'] as List<dynamic>?) ?? const <dynamic>[];
        await SupplementLogRepository.instance.upsertServerLogs(userId, data);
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

  Future<void> _updateSupplementAt(int index, Supplement next) async {
    final userId = await _resolveUserId();
    if (userId == null) return;

    await SupplementLogRepository.instance.updateLog(
      userId: userId,
      supplement: next,
    );
    await _reloadLocalOnly();
    unawaited(SyncService.instance.triggerSync());
  }

  Future<void> _handleAddSupplement() async {
    if (_supplements.length >= widget.maxItems) {
      CustomToast.show(
        context,
        'Maksimal ${widget.maxItems} suplemen. Hapus salah satu dulu.',
        isError: true,
      );
      return;
    }
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddSupplementPage()),
    );
    if (result != null && result is Supplement) {
      final userId = await _resolveUserId();
      if (userId == null) return;

      try {
        await SupplementLogRepository.instance.addLog(
          userId: userId,
          supplement: result,
        );
        await _reloadLocalOnly();
        unawaited(SyncService.instance.triggerSync());
      } catch (_) {
        if (mounted) {
          CustomToast.show(
            context,
            'Gagal menambahkan suplemen. Coba lagi.',
            isError: true,
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Suplemen Saya', _handleAddSupplement),
        const SizedBox(height: 12),
        _buildSupplementList(),
      ],
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onAction) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final takenCount = _supplements.where((s) => s.isTaken).length;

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
            if (_supplements.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                '$takenCount/${_supplements.length} diminum',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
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

  Widget _buildSupplementList() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final cardColor = isDark ? darkSurface : lightSurface;
    final border = isDark ? const Color(0xFF2E2A36) : const Color(0xFFEAE6F0);

    if (_isLoading && _supplements.isEmpty) {
      return _buildSupplementSkeleton(
        isDark: isDark,
        cardColor: cardColor,
        border: border,
      );
    }

    if (_supplements.isEmpty) {
      return _buildEmptyState(
        Icons.medication_outlined,
        'Belum ada suplemen yang dicatat',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: _supplements.length,
        separatorBuilder: (_, _) => Divider(
          height: 1,
          thickness: 1,
          indent: 70,
          endIndent: 16,
          color: border,
        ),
        itemBuilder: (context, index) {
          final supplement = _supplements[index];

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
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED)
                            .withValues(alpha: isDark ? 0.16 : 0.08),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _buildSupplementImage(supplement),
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
                                supplement.name,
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
                                  supplement.isTaken
                                      ? 'Sudah diminum'
                                      : 'Belum diminum',
                                  style: TextStyle(
                                    color: supplement.isTaken
                                        ? const Color(0xFF239A63)
                                        : textSecondary,
                                    fontSize: 12.5,
                                    height: 1.2,
                                    fontWeight: supplement.isTaken
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                                if (supplement.reminderTime != null) ...[
                                  Text(
                                    '  ·  ',
                                    style: TextStyle(
                                      color: textSecondary,
                                      fontSize: 12.5,
                                      height: 1.2,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _showTimePickerSheet(index),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.schedule_rounded,
                                          size: 13,
                                          color: textSecondary,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          supplement.reminderTime!
                                              .format(context),
                                          style: TextStyle(
                                            color: textSecondary,
                                            fontSize: 12.5,
                                            height: 1.2,
                                            fontWeight: FontWeight.w500,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                SyncStatusInlineLabel(
                                  status: supplement.syncStatus,
                                  textSecondary: textSecondary,
                                  fontSize: 12.0,
                                  onRetry: supplement.localId == null
                                      ? null
                                      : () {
                                          SyncService.instance.retryLogItem(
                                            table: 'supplement_logs_local',
                                            localId: supplement.localId!,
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
                    GestureDetector(
                      onTap: () {
                        _updateSupplementAt(
                          index,
                          supplement.copyWith(isTaken: !supplement.isTaken),
                        );
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: supplement.isTaken
                                ? const Color(0xFF239A63)
                                : Colors.transparent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: supplement.isTaken
                                  ? const Color(0xFF239A63)
                                  : textSecondary.withValues(alpha: 0.45),
                              width: 1.6,
                            ),
                          ),
                          child: supplement.isTaken
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 16,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSupplementSkeleton({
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
            indent: 70,
            endIndent: 16,
            color: border,
          ),
          itemBuilder: (_, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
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
                        width: 120,
                        decoration: BoxDecoration(
                          color: blockColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 11,
                        width: 84,
                        decoration: BoxDecoration(
                          color: blockColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: blockColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showTimePickerSheet(int index) {
    final supplement = _supplements[index];
    final TimeOfDay selectedTime = supplement.reminderTime ?? TimeOfDay.now();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? darkSurface : lightSurface;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final border = isDark ? darkBorder : const Color(0xFFEEEEEE);
    const kPrimary = AppPalette.rose;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        int tempHour = selectedTime.hour;
        int tempMinute = selectedTime.minute;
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
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? darkBorder : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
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
                                  : Colors.grey.shade500,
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
                            _updateSupplementAt(
                              index,
                              supplement.copyWith(
                                reminderTime: TimeOfDay(
                                  hour: tempHour,
                                  minute: tempMinute,
                                ),
                              ),
                            );
                          },
                          child: const Text(
                            'Simpan',
                            style: TextStyle(
                              color: AppPalette.rose,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: border),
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
                              color: kPrimary.withValues(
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
                                              ? kPrimary
                                              : (isDark
                                                  ? darkTextSecondary
                                                  : Colors.grey.shade400),
                                        ),
                                        child:
                                            Text(i.toString().padLeft(2, '0')),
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
                                              ? kPrimary
                                              : (isDark
                                                  ? darkTextSecondary
                                                  : Colors.grey.shade400),
                                        ),
                                        child:
                                            Text(i.toString().padLeft(2, '0')),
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
                  _supplements[index].name,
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
                if (_supplements[index].syncStatus == SyncStatus.failed &&
                    _supplements[index].localId != null) ...[
                  _buildBottomSheetOption(
                    icon: Icons.refresh_rounded,
                    title: 'Coba Sinkronkan Ulang',
                    color: AppPalette.rose,
                    onTap: () {
                      final localId = _supplements[index].localId!;
                      Navigator.pop(sheetCtx);
                      unawaited(
                        SyncService.instance.retryLogItem(
                          table: 'supplement_logs_local',
                          localId: localId,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                _buildBottomSheetOption(
                  icon: Icons.edit_rounded,
                  title: 'Detail & Pengingat',
                  color: textPrimary,
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SupplementDetailPage(
                          supplement: _supplements[index],
                        ),
                      ),
                    );
                    if (result != null && result is Supplement) {
                      _updateSupplementAt(index, result);
                    }
                  },
                ),
                const SizedBox(height: 10),
                _buildBottomSheetOption(
                  icon: Icons.delete_outline_rounded,
                  title: 'Hapus',
                  color: Colors.red,
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    final userId = await _resolveUserId();
                    if (userId == null) return;
                    final target = _supplements[index];
                    final deleted = await SupplementLogRepository.instance
                        .deleteLog(userId: userId, supplement: target);
                    if (deleted) {
                      await _reloadLocalOnly();
                      unawaited(SyncService.instance.triggerSync());
                    }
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

  Widget _buildSupplementImage(Supplement supplement) {
    final imageUrl = supplement.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        fit: BoxFit.cover,
        placeholder: (context, url) => const Center(
          child: Icon(
            Icons.medication_rounded,
            color: Color(0xFF8B5CF6),
            size: 20,
          ),
        ),
        errorWidget: (context, url, error) => const Icon(
          Icons.medication_rounded,
          color: Color(0xFF8B5CF6),
          size: 22,
        ),
      );
    }
    return const Icon(
      Icons.medication_rounded,
      color: Color(0xFF8B5CF6),
      size: 22,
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
}
