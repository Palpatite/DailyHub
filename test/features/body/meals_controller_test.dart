import 'dart:io';

import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/data/meal_entry.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daily_hub_meals_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await LocalStore.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('groups meals by descending day key and sorts day meals ascending', () async {
    final controller = MealsController();
    final day1 = DateTime(2026, 12, 24, 12, 30);
    final day2Lunch = DateTime(2026, 12, 25, 12, 15);
    final day2Breakfast = DateTime(2026, 12, 25, 8, 0);

    await controller.add(mealType: MealType.lunch, note: '面条', eatenAt: day1);
    await controller.add(
      mealType: MealType.lunch,
      note: '鸡胸肉沙拉',
      eatenAt: day2Lunch,
      imageLocalPath: '/tmp/salad.jpg',
    );
    await controller.add(
      mealType: MealType.breakfast,
      note: '豆浆油条',
      eatenAt: day2Breakfast,
    );

    final grouped = controller.mealsGroupedByDay;
    expect(grouped.keys.toList(), ['2026-12-25', '2026-12-24']);
    expect(
      controller.mealsForDay(DateTime(2026, 12, 25)).map((m) => m.note).toList(),
      ['豆浆油条', '鸡胸肉沙拉'],
    );
    expect(
      controller.mealsForDay(DateTime(2026, 12, 25)).last.imageLocalPath,
      '/tmp/salad.jpg',
    );
  });

  test('softDelete hides meal from active queries but preserves tombstone', () async {
    final controller = MealsController();
    final meal = await controller.add(
      mealType: MealType.dinner,
      note: '轻食碗',
      eatenAt: DateTime(2026, 12, 25, 18, 30),
    );

    await controller.softDelete(meal.id);

    expect(controller.entries, isEmpty);
    expect(controller.mealsForDay(DateTime(2026, 12, 25)), isEmpty);

    final raw = LocalStore.readBoxMaps(LocalStore.mealsBox);
    expect(raw, hasLength(1));
    expect(raw.first['deletedAt'], isNotNull);
  });

  test('persists meals across LocalStore close and reopen', () async {
    final controller = MealsController();
    final saved = await controller.add(
      mealType: MealType.dinner,
      note: '三文鱼波奇饭',
      imageLocalPath: '/tmp/poke.jpg',
    );

    await LocalStore.close();
    await LocalStore.initForTest(tempDir.path);

    final reloaded = MealsController();
    expect(reloaded.entries, hasLength(1));
    expect(reloaded.entries.first.id, saved.id);
    expect(reloaded.entries.first.note, '三文鱼波奇饭');
    expect(reloaded.entries.first.imageLocalPath, '/tmp/poke.jpg');
  });
}
