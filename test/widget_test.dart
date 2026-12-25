import 'package:daily_hub/app/daily_hub_app.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  setUp(() {
    LocalStore.initInMemoryForTest();
  });

  tearDown(() async {
    await LocalStore.close();
  });

  testWidgets('DailyHubApp navigates all 4 tabs and switches dark theme', (tester) async {
    final settings = SettingsController();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(create: (_) => WeightController()),
          ChangeNotifierProvider(create: (_) => MealsController()),
          ChangeNotifierProvider(create: (_) => HabitsController()),
        ],
        child: const DailyHubApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Starts on Body tab
    expect(find.text('身体与习惯'), findsOneWidget);

    // Switch to Items placeholder tab
    await tester.tap(find.text('物品'));
    await tester.pumpAndSettle();
    expect(find.text('M2 即将上线'), findsOneWidget);

    // Switch to Tools placeholder tab
    await tester.tap(find.text('工具'));
    await tester.pumpAndSettle();
    expect(find.text('M3 即将上线'), findsOneWidget);

    // Switch to Settings tab and select dark theme
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('外观与主题'), findsOneWidget);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(settings.themeMode, ThemeMode.dark);
  });
}
