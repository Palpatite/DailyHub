import 'package:daily_hub/app/daily_hub_app.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStore.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider(create: (_) => WeightController()),
        ChangeNotifierProvider(create: (_) => MealsController()),
        ChangeNotifierProvider(create: (_) => HabitsController()),
      ],
      child: const DailyHubApp(),
    ),
  );
}
