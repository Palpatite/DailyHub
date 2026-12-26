import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:daily_hub/features/settings/widgets/s3_sync_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          title: Text('设置'),
          floating: true,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          sliver: SliverList.list(
            children: [
              HubCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(LucideIcons.palette, size: 18, color: accent),
                        const SizedBox(width: 8),
                        const Text(
                          '外观与主题',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('跟随系统'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('浅色'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('深色'),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (set) {
                        if (set.isNotEmpty) {
                          settings.setThemeMode(set.first);
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '强调色',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final c in AppPalette.accentChoices)
                          GestureDetector(
                            onTap: () => settings.setAccentColor(c),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: settings.accentColor.toARGB32() ==
                                        c.toARGB32()
                                    ? Border.all(
                                        color: context.colors.onSurface,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const S3SyncCard(),
            ],
          ),
        ),
      ],
    );
  }
}
