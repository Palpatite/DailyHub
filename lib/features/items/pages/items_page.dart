import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:daily_hub/features/items/state/items_controller.dart';
import 'package:daily_hub/features/items/widgets/item_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  ItemCategory? _filter;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ItemsController>();
    final items = controller.byCategory(_filter);
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          title: const Text('物品与提醒'),
          floating: true,
          actions: [
            IconButton(
              onPressed: () => showItemSheet(context),
              icon: Icon(LucideIcons.plus, color: accent),
              tooltip: '添加物品提醒',
            ),
            const SizedBox(width: 8),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          sliver: SliverList.list(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _FilterChip(
                    label: '全部',
                    selected: _filter == null,
                    onTap: () => setState(() => _filter = null),
                  ),
                  for (final cat in ItemCategory.values)
                    _FilterChip(
                      label: cat.label,
                      selected: _filter == cat,
                      onTap: () => setState(() => _filter = cat),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (items.isEmpty)
                HubCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 32,
                  ),
                  child: Column(
                    children: [
                      Icon(LucideIcons.packageCheck, size: 28, color: accent),
                      const SizedBox(height: 10),
                      Text(
                        '还没有过保或临期提醒，点右上角 + 添加一条',
                        style: TextStyle(color: tokens.muted, fontSize: 13),
                      ),
                    ],
                  ),
                )
              else
                for (final item in items) ...[
                  _ItemCard(item: item),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.primary;
    final muted = context.tokens.muted;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: HubMotion.fast,
        curve: HubMotion.emphasized,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.16) : context.colors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? accent : context.tokens.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? accent : muted,
          ),
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item});

  final TrackedItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final status = item.status();
    final days = item.daysRemaining();
    final badgeColor = switch (status) {
      ExpiryStatus.expired => tokens.danger,
      ExpiryStatus.expiringSoon => tokens.warning,
      ExpiryStatus.safe => tokens.success,
    };
    final badgeText = days < 0
        ? '已过期 ${-days} 天'
        : (days == 0 ? '今天到期' : '剩 $days 天');
    final dateStr =
        '${item.expiryDate.year}-${item.expiryDate.month.toString().padLeft(2, '0')}-${item.expiryDate.day.toString().padLeft(2, '0')}';

    return HubCard(
      onTap: () => showItemSheet(context, editing: item),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              item.category == ItemCategory.electronics
                  ? LucideIcons.cpu
                  : LucideIcons.pill,
              size: 19,
              color: badgeColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.category.label} · 到期 $dateStr${item.note != null ? ' · ${item.note}' : ''}',
                  style: TextStyle(fontSize: 12, color: tokens.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: badgeColor,
              ),
            ),
          ),
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            icon: Icon(LucideIcons.ellipsisVertical, size: 17, color: tokens.muted),
            onSelected: (action) {
              final ctrl = context.read<ItemsController>();
              if (action == 'archive') ctrl.archive(item.id);
              if (action == 'delete') ctrl.softDelete(item.id);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'archive', child: Text('归档')),
              PopupMenuItem(value: 'delete', child: Text('删除')),
            ],
          ),
        ],
      ),
    );
  }
}
