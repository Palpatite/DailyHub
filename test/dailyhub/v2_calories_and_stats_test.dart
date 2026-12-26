import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/habits/state/habits_controller.dart';
import 'package:streak/services/backup_service.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v2_t1_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('MealEntry & MealsController calories + daily goal', () {
    test('serializes calories and keeps backward compatibility when absent', () {
      final legacy = MealEntry.fromMap({
        'id': 'm-old',
        'eatenAt': DateTime(2026, 3, 10, 8, 0).toIso8601String(),
        'mealType': 'breakfast',
        'description': '豆浆油条',
        'updatedAt': DateTime(2026, 3, 10, 8, 0).toIso8601String(),
      });
      expect(legacy.calories, isNull);

      final withCal = legacy.copyWith(calories: 480);
      final restored = MealEntry.fromMap(withCal.toMap());
      expect(restored.calories, 480);
    });

    test('computes daily calories, meal-type breakdown, and year-scoped streak', () async {
      final ctrl = MealsController();
      expect(ctrl.dailyCalorieGoal, 0);
      await ctrl.setDailyCalorieGoal(1800);
      expect(ctrl.dailyCalorieGoal, 1800);

      await ctrl.addMeal(
        mealType: MealType.breakfast,
        description: '燕麦鸡蛋',
        calories: 420,
        eatenAt: DateTime(2026, 3, 10, 8, 0),
      );
      await ctrl.addMeal(
        mealType: MealType.lunch,
        description: '牛肉饭',
        calories: 680,
        eatenAt: DateTime(2026, 3, 10, 12, 30),
      );
      await ctrl.addMeal(
        mealType: MealType.dinner,
        description: '鸡胸肉沙拉',
        calories: 450,
        eatenAt: DateTime(2026, 3, 10, 19, 0),
      );
      await ctrl.addMeal(
        mealType: MealType.lunch,
        description: '去年午餐',
        calories: 500,
        eatenAt: DateTime(2025, 12, 31, 12, 0),
      );

      expect(ctrl.caloriesOnDay(DateTime(2026, 3, 10)), 1550);
      final byType = ctrl.caloriesByTypeInYear(2026);
      expect(byType[MealType.breakfast], 420);
      expect(byType[MealType.lunch], 680);
      expect(byType[MealType.dinner], 450);
      expect(byType[MealType.snack], 0);

      expect(ctrl.averageDailyCaloriesInYear(2026), closeTo(1550, 0.01));
      expect(ctrl.longestStreakInYear(2026), 1);
      expect(ctrl.longestStreakInYear(2025), 1);
    });
  });

  group('WeightController year-scoped latest & backup updatedAt merge', () {
    test('returns year-scoped latest weight', () async {
      final w = WeightController();
      await w.addWeight(weightKg: 72.0, recordedAt: DateTime(2025, 11, 1));
      await w.addWeight(weightKg: 68.5, recordedAt: DateTime(2026, 3, 1));
      expect(w.latestInYear(2025)?.weightKg, 72.0);
      expect(w.latestInYear(2026)?.weightKg, 68.5);
      expect(w.latestInYear(2024), isNull);
    });

    test('backup merge updates existing weight when incoming updatedAt is newer', () async {
      final older = WeightEntry(
        id: 'w-same',
        recordedAt: DateTime(2026, 3, 1),
        weightKg: 70.0,
        updatedAt: DateTime(2026, 3, 1, 8, 0),
      );
      await LocalStore.writeWeight(older);

      final newer = older.copyWith(
        weightKg: 69.2,
        updatedAt: DateTime(2026, 3, 1, 9, 0),
      );
      final habits = HabitsController();
      await habits.applyBackupForTest(
        BackupData(
          habits: const [],
          notes: const [],
          focus: const [],
          todos: const [],
          todoTags: const [],
          categories: const [],
          weights: [newer],
          skipped: 0,
        ),
        replace: false,
      );

      expect(LocalStore.readWeights().single.weightKg, closeTo(69.2, 0.001));
    });
  });
}
