import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/glass.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/body/widgets/body_fat_sheet.dart';
import 'package:streak/features/statistics/widgets/body_fat_stats_view.dart';

class BodyFatDetailsPage extends StatelessWidget {
  const BodyFatDetailsPage({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    BodyFatController controller,
    BodyFatEntry entry,
  ) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '删除体脂率记录',
      message:
          '确定删除 ${DateFormat('yyyy-MM-dd').format(entry.recordedAt)} 的 ${entry.bodyFatPercent.toStringAsFixed(1)}% 吗？',
      confirmLabel: '删除',
      icon: LucideIcons.trash2,
    );
    if (ok == true) {
      await controller.deleteBodyFat(entry.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BodyFatController>();
    final entries = controller.entries;
    final scheme = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('体脂率记录'),
        actions: [
          GlassIconButton(
            icon: LucideIcons.plus,
            tooltip: '记录体脂率',
            onTap: () => showBodyFatSheet(context),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: context.pagePadding(16, 12, 16, 40),
        children: [
          BodyFatStatsView(year: AppClock.now().year),
          const SizedBox(height: 18),
          Text(
            '历史记录 (${entries.length})',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '暂无体脂率记录，点击右上角 + 添加第一条吧',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, color: context.tokens.muted),
                ),
              ),
            )
          else
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ListTile(
                      onTap: () =>
                          showBodyFatSheet(context, editing: entries[i]),
                      title: Text(
                        '${entries[i].bodyFatPercent.toStringAsFixed(1)} %',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        [
                          DateFormat('yyyy-MM-dd HH:mm')
                              .format(entries[i].recordedAt),
                          if (entries[i].note.isNotEmpty) entries[i].note,
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 12,
                          color: context.tokens.muted,
                        ),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 16,
                          color: context.tokens.muted,
                        ),
                        onPressed: () =>
                            _confirmDelete(context, controller, entries[i]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
