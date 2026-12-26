import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_button.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/settings/state/sync_controller.dart';
import 'package:daily_hub/features/settings/widgets/s3_config_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class S3SyncCard extends StatelessWidget {
  const S3SyncCard({super.key});

  String _formatTime(DateTime t) {
    final m = t.month.toString().padLeft(2, '0');
    final d = t.day.toString().padLeft(2, '0');
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$m-$d $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncController>();
    final cfg = sync.config;
    final accent = context.colors.primary;
    final tokens = context.tokens;

    final scheduleText = cfg.syncIntervalMinutes > 0
        ? '每 ${cfg.syncIntervalMinutes} 分钟定时同步'
        : '定时同步已关闭';
    final startText = cfg.autoSyncOnStart ? '启动自动同步' : '仅手动同步';

    return HubCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.cloud, size: 18, color: accent),
              const SizedBox(width: 8),
              const Text(
                'S3 云端同步',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => showS3ConfigSheet(context),
                child: Text(cfg.isConfigured ? '修改配置' : '去配置'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            cfg.isConfigured
                ? 'Bucket：${cfg.bucket} · $startText · $scheduleText'
                : '支持 Cloudflare R2 / AWS S3 / 阿里云 OSS / MinIO，凭证仅存本机。',
            style: TextStyle(fontSize: 12.5, height: 1.45, color: tokens.muted),
          ),
          if (sync.lastSyncAt != null || sync.lastMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (sync.lastSyncAt != null)
                  '上次同步：${_formatTime(sync.lastSyncAt!)}',
                if (sync.lastMessage != null) sync.lastMessage!,
              ].join(' · '),
              style: TextStyle(
                fontSize: 12,
                color: sync.state == SyncUiState.error
                    ? tokens.danger
                    : tokens.success,
              ),
            ),
          ],
          if (cfg.isConfigured) ...[
            const SizedBox(height: 14),
            HubButton(
              label: sync.state == SyncUiState.syncing ? '正在同步…' : '立即同步',
              icon: LucideIcons.refreshCw,
              onPressed: sync.state == SyncUiState.syncing
                  ? null
                  : () => sync.syncNow(),
            ),
          ],
        ],
      ),
    );
  }
}
