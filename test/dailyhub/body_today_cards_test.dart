import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/body/widgets/body_today_cards.dart';
import 'package:streak/features/habits/widgets/habit_heatmap.dart';

Widget _wrap({
  required WeightController weights,
  required MealsController meals,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<WeightController>.value(value: weights),
      ChangeNotifierProvider<MealsController>.value(value: meals),
    ],
    child: MaterialApp(
      theme: AppTheme.light(const Color(0xFF7C3AED), 0),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('renders empty state safely across week, month, and year modes',
      (tester) async {
    final weights = WeightController(initialEntries: const [], persist: false);
    final meals = MealsController(initialEntries: const [], persist: false);

    for (final mode in HeatmapMode.values) {
      await tester.pumpWidget(_wrap(
        weights: weights,
        meals: meals,
        child: BodyTodayCards(
          mode: mode,
          filter: BodySectionFilter.all,
          compact: false,
          onOpenWeightDetails: () {},
          onOpenMealDetails: () {},
          onQuickAddWeight: () {},
          onQuickAddMeal: () {},
        ),
      ));
      await tester.pump();
      expect(find.text('体重'), findsOneWidget);
      expect(find.text('饮食'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('handles single weight point safely, filters by sub-tab, and fires tap callbacks',
      (tester) async {
    final now = DateTime.now();
    final weights = WeightController(
      initialEntries: [
        WeightEntry(
          id: 'w1',
          recordedAt: now,
          weightKg: 68.4,
          updatedAt: now,
        ),
      ],
      persist: false,
    );
    final meals = MealsController(
      initialEntries: [
        MealEntry(
          id: 'm1',
          eatenAt: now,
          mealType: MealType.lunch,
          description: '番茄炒蛋盖饭',
          updatedAt: now,
        ),
      ],
      persist: false,
    );

    var openedWeight = 0;
    var openedMeal = 0;
    await tester.pumpWidget(_wrap(
      weights: weights,
      meals: meals,
      child: BodyTodayCards(
        mode: HeatmapMode.month,
        filter: BodySectionFilter.all,
        compact: false,
        onOpenWeightDetails: () => openedWeight++,
        onOpenMealDetails: () => openedMeal++,
        onQuickAddWeight: () {},
        onQuickAddMeal: () {},
      ),
    ));
    await tester.pump();

    expect(find.textContaining('68.4'), findsOneWidget);
    expect(find.textContaining('番茄炒蛋盖饭'), findsOneWidget);

    await tester.tap(find.text('体重'));
    await tester.pump();
    expect(openedWeight, 1);

    await tester.tap(find.text('饮食'));
    await tester.pump();
    expect(openedMeal, 1);

    // Filter to weight only
    await tester.pumpWidget(_wrap(
      weights: weights,
      meals: meals,
      child: BodyTodayCards(
        mode: HeatmapMode.week,
        filter: BodySectionFilter.weight,
        compact: true,
        onOpenWeightDetails: () {},
        onOpenMealDetails: () {},
        onQuickAddWeight: () {},
        onQuickAddMeal: () {},
      ),
    ));
    await tester.pump();
    expect(find.text('体重'), findsOneWidget);
    expect(find.text('饮食'), findsNothing);
  });
}
