import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/app/theme/app_theme.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/data/meal_entry.dart';
import 'package:daily_hub/features/body/pages/body_page.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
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

  Widget wrapBody({
    required WeightController weight,
    required MealsController meals,
    required HabitsController habits,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: weight),
        ChangeNotifierProvider.value(value: meals),
        ChangeNotifierProvider.value(value: habits),
      ],
      child: MaterialApp(
        theme: AppTheme.light(AppPalette.kleinBlue),
        home: const Scaffold(body: BodyPage()),
      ),
    );
  }

  testWidgets('renders empty weight state cleanly without crashing', (tester) async {
    await tester.pumpWidget(wrapBody(
      weight: WeightController(),
      meals: MealsController(),
      habits: HabitsController(),
    ));

    expect(find.text('体重趋势'), findsOneWidget);
    expect(find.textContaining('记录第一条体重'), findsOneWidget);
  });

  testWidgets('renders single weight point without fl_chart crash and toggles habit', (tester) async {
    final weight = WeightController();
    final meals = MealsController();
    final habits = HabitsController();

    await weight.add(weightKg: 68.5);
    await meals.add(mealType: MealType.breakfast, note: '燕麦牛奶');
    final habit = await habits.create(name: '早睡', colorValue: 0xFF002FA7);

    await tester.pumpWidget(wrapBody(
      weight: weight,
      meals: meals,
      habits: habits,
    ));
    await tester.pumpAndSettle();

    expect(find.text('68.5 kg'), findsOneWidget);
    expect(find.text('燕麦牛奶'), findsOneWidget);
    expect(find.text('早睡'), findsOneWidget);

    await tester.tap(find.byKey(Key('habit_toggle_${habit.id}')));
    await tester.pumpAndSettle();

    expect(habits.activeHabits.first.isCompletedOn(DateTime.now()), isTrue);
    expect(find.text('1 天'), findsOneWidget);
  });
}
