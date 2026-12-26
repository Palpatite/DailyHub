import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/features/settings/widgets/settings_rows.dart';
import 'package:streak/features/sync/state/sync_controller.dart';
import 'package:streak/features/sync/widgets/s3_config_sheet.dart';

class S3SyncCard extends StatelessWidget {
  const S3SyncCard({super.key});

  String _subtitle(SyncController sync) {
    if (!sync.isConfigured) {
      return '配置腾讯云 COS / S3，多端同步习惯、身体记录、饮食照片与物品';
    }
    if (sync.status == SyncStatus.syncing) {
      return '正在同步云端数据与饮食照片...';
    }
    if (sync.status == SyncStatus.error && sync.lastError != null) {
      return '上次同步失败：${sync.lastError}';
    }
    final last = sync.lastSyncAt;
    final bucket = sync.config.bucket;
    if (last == null) {
      return '已配置 $bucket · 尚未同步';
    }
    final formatted = DateFormat('MM-dd HH:mm').format(last);
    final report = sync.lastReport;
    if (report != null && (report.photosUploaded > 0 || report.photosDownloaded > 0)) {
      return '已同步 $formatted · 照片 ↑${report.photosUploaded} ↓${report.photosDownloaded}';
    }
    return '已同步 $formatted · $bucket';
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncController>();
    final scheme = context.colors;
    final tokens = context.tokens;

    final Color tint;
    final IconData icon;
    if (!sync.isConfigured) {
      tint = scheme.primary;
      icon = LucideIcons.cloudOff;
    } else if (sync.status == SyncStatus.error) {
      tint = tokens.danger;
      icon = LucideIcons.cloudAlert;
    } else if (sync.status == SyncStatus.syncing) {
      tint = scheme.primary;
      icon = LucideIcons.refreshCw;
    } else {
      tint = tokens.success;
      icon = LucideIcons.cloudCheck;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(icon: icon, tint: tint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'S3 云端同步',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _subtitle(sync),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: sync.status == SyncStatus.error
                              ? tokens.danger
                              : tokens.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (sync.isConfigured) ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: sync.status == SyncStatus.syncing
                          ? null
                          : () async {
                              final ok = await sync.syncNow();
                              if (!context.mounted) return;
                              if (ok) {
                                AppSnackbar.success(context, 'S3 云端同步完成');
                              } else {
                                AppSnackbar.error(
                                  context,
                                  sync.lastError ?? '同步失败，请检查网络或配置',
                                );
                              }
                            },
                      icon: sync.status == SyncStatus.syncing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.refreshCw, size: 15),
                      label: Text(
                        sync.status == SyncStatus.syncing ? '同步中...' : '立即同步',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showS3ConfigSheet(context),
                    icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
                    label: Text(sync.isConfigured ? '同步配置' : '配置腾讯云 COS / S3'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
