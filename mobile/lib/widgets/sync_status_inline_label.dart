import 'package:flutter/material.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/theme/app_colors.dart';

/// Label status sinkronisasi satu baris dengan tinggi tetap agar tidak menggeser layout.
class SyncStatusInlineLabel extends StatelessWidget {
  const SyncStatusInlineLabel({
    super.key,
    required this.status,
    required this.textSecondary,
    this.onRetry,
    this.fontSize = 12.0,
  });

  final SyncStatus status;
  final Color textSecondary;
  final VoidCallback? onRetry;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (status == SyncStatus.synced) {
      return const SizedBox.shrink();
    }

    if (status == SyncStatus.pending) {
      return Flexible(
        child: Text(
          '  ·  Menunggu sync',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textSecondary,
            fontSize: fontSize,
            height: 1.2,
            fontWeight: FontWeight.w400,
          ),
        ),
      );
    }

    if (status == SyncStatus.syncing) {
      return Flexible(
        child: Text(
          '  ·  Menyinkronkan',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppPalette.rose,
            fontSize: fontSize,
            height: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    return Flexible(
      child: GestureDetector(
        onTap: onRetry,
        behavior: HitTestBehavior.opaque,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '  ·  ',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: fontSize,
                  height: 1.2,
                ),
              ),
              TextSpan(
                text: 'Gagal sync',
                style: TextStyle(
                  color: const Color(0xFFD97706),
                  fontSize: fontSize,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (onRetry != null)
                TextSpan(
                  text: ' · Coba lagi',
                  style: TextStyle(
                    color: AppPalette.rose,
                    fontSize: fontSize,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
