import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/body/pages/body_page.dart';
import 'package:daily_hub/features/items/pages/items_page.dart';
import 'package:daily_hub/features/settings/pages/settings_page.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _selectTab(int index) {
    if (_index == index) return;
    setState(() => _index = index);
  }

  Widget _buildPage(int index) {
    return switch (index) {
      0 => BodyPage(key: const ValueKey('tab_0'), onOpenItems: () => _selectTab(1)),
      1 => const ItemsPage(key: ValueKey('tab_1')),
      2 => const _MilestonePlaceholderPage(
          key: ValueKey('tab_2'),
          title: '随手工具',
          milestone: 'M3',
          icon: LucideIcons.fileText,
          description: '纯查看器模式的 Markdown 阅读与支持目录跳转（TOC）的 PDF 查看将在 M3 接入。',
        ),
      _ => const SettingsPage(key: ValueKey('tab_3')),
    };
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final content = AnimatedSwitcher(
      duration: HubMotion.quick,
      switchInCurve: HubMotion.emphasized,
      switchOutCurve: HubMotion.emphasized,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.015),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: _buildPage(_index),
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(LucideIcons.heartPulse),
                  label: Text('身体'),
                ),
                NavigationRailDestination(
                  icon: Icon(LucideIcons.packageCheck),
                  label: Text('物品'),
                ),
                NavigationRailDestination(
                  icon: Icon(LucideIcons.fileText),
                  label: Text('工具'),
                ),
                NavigationRailDestination(
                  icon: Icon(LucideIcons.settings),
                  label: Text('设置'),
                ),
              ],
            ),
            VerticalDivider(width: 1, color: context.tokens.cardBorder),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: content,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: content,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(LucideIcons.heartPulse),
            label: '身体',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.packageCheck),
            label: '物品',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.fileText),
            label: '工具',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.settings),
            label: '设置',
          ),
        ],
      ),
    );
  }
}

class _MilestonePlaceholderPage extends StatelessWidget {
  const _MilestonePlaceholderPage({
    super.key,
    required this.title,
    required this.milestone,
    required this.icon,
    required this.description,
  });

  final String title;
  final String milestone;
  final IconData icon;
  final String description;

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return CustomScrollView(
      slivers: [
        SliverAppBar(title: Text(title), floating: true),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: HubCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$milestone 即将上线',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Icon(icon, size: 28, color: accent),
                  const SizedBox(height: 10),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: tokens.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
