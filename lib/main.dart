import 'package:daily_hub/app/daily_hub_app.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:daily_hub/features/items/state/items_controller.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:daily_hub/services/notification_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStore.init();

  final notifications = NotificationService();
  try {
    await notifications.init();
  } catch (_) {}

  final itemsController = ItemsController(
    onItemChanged: (item) => notifications.syncItem(item),
    onReloaded: (all) => notifications.syncAll(all),
  );
  try {
    await notifications.syncAll(itemsController.allItems);
  } catch (_) {}

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider(create: (_) => WeightController()),
        ChangeNotifierProvider(create: (_) => MealsController()),
        ChangeNotifierProvider(create: (_) => HabitsController()),
        ChangeNotifierProvider.value(value: itemsController),
      ],
      child: const DailyHubApp(),
    ),
  );
}
