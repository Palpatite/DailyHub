import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/body/widgets/body_today_cards.dart';
import 'package:streak/features/habits/widgets/habit_heatmap.dart';

Widget _wrap({
  required WeightController weights,
  required BodyFatController bodyFats,
  required MealsController meals,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<WeightController>.value(value: weights),
      ChangeNotifierProvider<BodyFatController>.value(value: bodyFats),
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
    final bodyFats = BodyFatController(initialEntries: const [], persist: false);
    final meals = MealsController(initialEntries: const [], persist: false);

    for (final mode in HeatmapMode.values) {
      for (final filter in BodySectionFilter.values) {
        await tester.pumpWidget(_wrap(
          weights: weights,
          bodyFats: bodyFats,
          meals: meals,
          child: BodyTodayCards(
            mode: mode,
            filter: filter,
            compact: false,
            onOpenWeightDetails: () {},
            onOpenBodyFatDetails: () {},
            onOpenMealDetails: () {},
            onQuickAddWeight: () {},
            onQuickAddBodyFat: () {},
            onQuickAddMeal: () {},
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('switches between weight, bodyFat, and meal cards and fires tap callbacks',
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
    final bodyFats = BodyFatController(
      initialEntries: [
        BodyFatEntry(
          id: 'b1',
          recordedAt: now,
          bodyFatPercent: 18.6,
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
    var openedBodyFat = 0;
    var openedMeal = 0;

    await tester.pumpWidget(_wrap(
      weights: weights,
      bodyFats: bodyFats,
      meals: meals,
      child: BodyTodayCards(
        mode: HeatmapMode.month,
        filter: BodySectionFilter.weight,
        compact: false,
        onOpenWeightDetails: () => openedWeight++,
        onOpenBodyFatDetails: () => openedBodyFat++,
        onOpenMealDetails: () => openedMeal++,
        onQuickAddWeight: () {},
        onQuickAddBodyFat: () {},
        onQuickAddMeal: () {},
      ),
    ));
    await tester.pump();
    expect(find.textContaining('68.4'), findsOneWidget);
    await tester.tap(find.text('体重'));
    await tester.pump();
    expect(openedWeight, 1);

    await tester.pumpWidget(_wrap(
      weights: weights,
      bodyFats: bodyFats,
      meals: meals,
      child: BodyTodayCards(
        mode: HeatmapMode.month,
        filter: BodySectionFilter.bodyFat,
        compact: false,
        onOpenWeightDetails: () => openedWeight++,
        onOpenBodyFatDetails: () => openedBodyFat++,
        onOpenMealDetails: () => openedMeal++,
        onQuickAddWeight: () {},
        onQuickAddBodyFat: () {},
        onQuickAddMeal: () {},
      ),
    ));
    await tester.pump();
    expect(find.textContaining('18.6'), findsOneWidget);
    await tester.tap(find.text('体脂率'));
    await tester.pump();
    expect(openedBodyFat, 1);

    await tester.pumpWidget(_wrap(
      weights: weights,
      bodyFats: bodyFats,
      meals: meals,
      child: BodyTodayCards(
        mode: HeatmapMode.month,
        filter: BodySectionFilter.meal,
        compact: false,
        onOpenWeightDetails: () => openedWeight++,
        onOpenBodyFatDetails: () => openedBodyFat++,
        onOpenMealDetails: () => openedMeal++,
        onQuickAddWeight: () {},
        onQuickAddBodyFat: () {},
        onQuickAddMeal: () {},
      ),
    ));
    await tester.pump();
    expect(find.textContaining('番茄炒蛋盖饭'), findsOneWidget);
    await tester.tap(find.text('饮食'));
    await tester.pump();
    expect(openedMeal, 1);
  });
}
