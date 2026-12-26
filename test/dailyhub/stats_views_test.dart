import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/statistics/widgets/item_stats_view.dart';
import 'package:streak/features/statistics/widgets/meal_stats_view.dart';
import 'package:streak/features/statistics/widgets/weight_stats_view.dart';
import 'dart:io';
import 'package:hive_ce_flutter/hive_flutter.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    await initializeDateFormatting();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_stats_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await Hive.close().timeout(
      const Duration(seconds: 2),
      onTimeout: () => const <void>[],
    );
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } on FileSystemException {
      return;
    }
  });

  Widget wrap({
    required Widget child,
    WeightController? weights,
    MealsController? meals,
    ItemsController? items,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>(
          create: (_) => SettingsController(),
        ),
        ChangeNotifierProvider<WeightController>.value(
          value: weights ?? WeightController(initialEntries: const [], persist: false),
        ),
        ChangeNotifierProvider<MealsController>.value(
          value: meals ?? MealsController(initialEntries: const [], persist: false),
        ),
        ChangeNotifierProvider<ItemsController>.value(
          value: items ??
              ItemsController(
                initialItems: const [],
                persist: false,
                onSchedule: (_) async {},
                onCancel: (_) async {},
              ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  testWidgets('WeightStatsView renders safely when empty and with data',
      (tester) async {
    final emptyWeights = WeightController(initialEntries: const [], persist: false);
    await tester.pumpWidget(wrap(
      weights: emptyWeights,
      child: const WeightStatsView(year: 2026),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('最新体重'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final populated = WeightController(
      initialEntries: [
        WeightEntry(
          id: 'w1',
          recordedAt: DateTime(2026, 2, 10),
          weightKg: 70.2,
          updatedAt: DateTime(2026, 2, 10),
        ),
        WeightEntry(
          id: 'w2',
          recordedAt: DateTime(2026, 3, 12),
          weightKg: 68.8,
          updatedAt: DateTime(2026, 3, 12),
        ),
      ],
      persist: false,
    );
    await tester.pumpWidget(wrap(
      weights: populated,
      child: const WeightStatsView(year: 2026),
    ));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.textContaining('68.8'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MealStatsView renders safely when empty and with data',
      (tester) async {
    final meals = MealsController(
      initialEntries: [
        MealEntry(
          id: 'm1',
          eatenAt: DateTime(2026, 3, 10, 8, 0),
          mealType: MealType.breakfast,
          description: '牛奶鸡蛋',
          updatedAt: DateTime(2026, 3, 10, 8, 0),
        ),
        MealEntry(
          id: 'm2',
          eatenAt: DateTime(2026, 3, 10, 12, 30),
          mealType: MealType.lunch,
          description: '牛肉饭',
          updatedAt: DateTime(2026, 3, 10, 12, 30),
        ),
      ],
      persist: false,
    );
    await tester.pumpWidget(wrap(
      meals: meals,
      child: const MealStatsView(year: 2026),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('年度总餐数'), findsOneWidget);
    expect(find.text('餐次分布'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ItemStatsView filters medicine vs electronics and renders urgent list',
      (tester) async {
    final now = DateTime.now();
    final items = ItemsController(
      initialItems: [
        TrackedItem(
          id: 'i1',
          category: ItemCategory.medicine,
          name: '临期布洛芬',
          expiryDate: now.add(const Duration(days: 10)),
          remindDaysBefore: 30,
          updatedAt: now,
        ),
        TrackedItem(
          id: 'i2',
          category: ItemCategory.electronics,
          name: '在保耳机',
          expiryDate: now.add(const Duration(days: 180)),
          remindDaysBefore: 30,
          updatedAt: now,
        ),
      ],
      persist: false,
      onSchedule: (_) async {},
      onCancel: (_) async {},
    );

    await tester.pumpWidget(wrap(
      items: items,
      child: const ItemStatsView(categoryFilter: null),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('在管总数'), findsOneWidget);
    expect(find.text('临期布洛芬'), findsOneWidget);

    await tester.pumpWidget(wrap(
      items: items,
      child: const ItemStatsView(categoryFilter: ItemCategory.electronics),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('临期布洛芬'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
