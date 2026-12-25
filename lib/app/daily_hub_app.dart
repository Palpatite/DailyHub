import 'package:daily_hub/app/home_shell.dart';
import 'package:daily_hub/app/theme/app_theme.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class DailyHubApp extends StatelessWidget {
  const DailyHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    return MaterialApp(
      title: 'DailyHub',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(settings.accentColor),
      darkTheme: AppTheme.dark(settings.accentColor),
      themeMode: settings.themeMode,
      home: const HomeShell(),
    );
  }
}
