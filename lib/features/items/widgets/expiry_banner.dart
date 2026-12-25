import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:daily_hub/features/items/state/items_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ExpiryBanner extends StatelessWidget {
  const ExpiryBanner({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ItemsController?>();
    if (controller == null) return const SizedBox.shrink();

    final urgent = controller.urgentItems();
    if (urgent.isEmpty) return const SizedBox.shrink();

    final first = urgent.first;
    final hasExpired = first.status() == ExpiryStatus.expired;
    final tokens = context.tokens;
    final tint = hasExpired ? tokens.danger : tokens.warning;
    final days = first.daysRemaining();
    final statusText = days < 0
        ? '已过期 ${-days} 天'
        : (days == 0 ? '今天到期' : '还剩 $days 天');
    final extra = urgent.length > 1 ? ' 等 ${urgent.length} 项' : '';

    return AnimatedSize(
      duration: HubMotion.quick,
      curve: HubMotion.emphasized,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: HubCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(LucideIcons.triangleAlert, size: 17, color: tint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${first.name}$extra',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${first.category.label} · $statusText',
                      style: TextStyle(fontSize: 12, color: tint),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, size: 18, color: tokens.muted),
            ],
          ),
        ),
      ),
    );
  }
}
