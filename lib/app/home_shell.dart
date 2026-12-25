import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:daily_hub/features/body/pages/body_page.dart';
import 'package:daily_hub/features/items/pages/items_page.dart';
import 'package:daily_hub/features/settings/pages/settings_page.dart';
import 'package:daily_hub/features/tools/pages/tools_page.dart';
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
      0 => BodyPage(
          key: const ValueKey('tab_0'),
          onOpenItems: () => _selectTab(1),
        ),
      1 => const ItemsPage(key: ValueKey('tab_1')),
      2 => const ToolsPage(key: ValueKey('tab_2')),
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
