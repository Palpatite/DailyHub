import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/services/backup_service.dart';
import 'package:streak/services/notification_service.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_task2_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('WeightController & WeightEntry', () {
    test('sorts entries descending, computes delta, and filters range', () async {
      final controller = WeightController();
      await controller.addWeight(
        weightKg: 70.5,
        recordedAt: DateTime(2026, 3, 1, 8, 0),
        note: 'morning',
      );
      await controller.addWeight(
        weightKg: 69.8,
        recordedAt: DateTime(2026, 3, 5, 8, 0),
      );
      await controller.addWeight(
        weightKg: 71.0,
        recordedAt: DateTime(2026, 2, 20, 8, 0),
      );

      expect(controller.entries.length, 3);
      expect(controller.latest!.weightKg, closeTo(69.8, 0.001));
      expect(controller.deltaFromPrevious, closeTo(-0.7, 0.001));

      final march = controller.inRange(
        DateTime(2026, 3, 1),
        DateTime(2026, 3, 31, 23, 59),
      );
      expect(march.map((e) => e.weightKg).toList(), [70.5, 69.8]);
    });

    test('rejects NaN, infinity, zero, and out-of-range weights', () async {
      final controller = WeightController();
      for (final bad in [double.nan, double.infinity, 0.0, -5.0, 501.0]) {
        await expectLater(
          () => controller.addWeight(weightKg: bad, recordedAt: DateTime(2026, 3, 1)),
          throwsArgumentError,
        );
      }
      expect(controller.entries, isEmpty);
    });

    test('soft-deletes entry and excludes it from active entries', () async {
      final controller = WeightController();
      final added = await controller.addWeight(
        weightKg: 68.0,
        recordedAt: DateTime(2026, 3, 10),
      );
      await controller.deleteWeight(added.id);
      expect(controller.entries, isEmpty);
      expect(LocalStore.readWeights().single.deletedAt, isNotNull);
    });
  });

  group('MealsController & MealEntry', () {
    test('groups meals by day, counts by type, and tracks daily streak', () async {
      final controller = MealsController();
      await controller.addMeal(
        mealType: MealType.breakfast,
        description: '燕麦牛奶',
        eatenAt: DateTime(2026, 3, 10, 8, 30),
      );
      await controller.addMeal(
        mealType: MealType.lunch,
        description: '鸡胸肉沙拉',
        eatenAt: DateTime(2026, 3, 10, 12, 30),
      );
      await controller.addMeal(
        mealType: MealType.dinner,
        description: '清蒸鱼',
        eatenAt: DateTime(2026, 3, 9, 19, 0),
      );

      expect(controller.entriesOnDay(DateTime(2026, 3, 10)).length, 2);
      expect(controller.countOnDay(DateTime(2026, 3, 9)), 1);
      expect(controller.currentStreak(DateTime(2026, 3, 10)), 2);

      final types = controller.typeCountsInYear(2026);
      expect(types[MealType.breakfast], 1);
      expect(types[MealType.lunch], 1);
      expect(types[MealType.dinner], 1);
      expect(types[MealType.snack], 0);
    });
  });

  group('TrackedItem & ItemsController', () {
    test('uses min(expiryDate, openedDate + paoDays) for medicine', () {
      final item = TrackedItem(
        id: 'med-1',
        category: ItemCategory.medicine,
        name: '眼药水',
        expiryDate: DateTime(2027, 12, 31),
        openedDate: DateTime(2026, 3, 1),
        paoDays: 30,
        remindDaysBefore: 7,
        updatedAt: DateTime(2026, 3, 1),
      );
      expect(item.effectiveExpiryDate, DateTime(2026, 3, 31));

      final earlierExpiry = TrackedItem(
        id: 'med-2',
        category: ItemCategory.medicine,
        name: '维生素',
        expiryDate: DateTime(2026, 3, 15),
        openedDate: DateTime(2026, 3, 1),
        paoDays: 90,
        remindDaysBefore: 7,
        updatedAt: DateTime(2026, 3, 1),
      );
      expect(earlierExpiry.effectiveExpiryDate, DateTime(2026, 3, 15));
    });

    test('computes uniform urgency and sorts expired -> expiringSoon -> safe', () async {
      final scheduled = <String>[];
      final cancelled = <String>[];
      final controller = ItemsController(
        onSchedule: (item) async => scheduled.add(item.id),
        onCancel: (id) async => cancelled.add(id),
      );

      final today = DateTime(2026, 3, 20);
      final safe = await controller.addItem(
        category: ItemCategory.electronics,
        name: '耳机',
        expiryDate: DateTime(2026, 10, 1),
        remindDaysBefore: 30,
      );
      final soon = await controller.addItem(
        category: ItemCategory.medicine,
        name: '布洛芬',
        expiryDate: DateTime(2026, 4, 10),
        remindDaysBefore: 30,
      );
      final expired = await controller.addItem(
        category: ItemCategory.medicine,
        name: '过期滴眼液',
        expiryDate: DateTime(2026, 3, 10),
        remindDaysBefore: 14,
      );

      expect(expired.urgency(today), ItemUrgency.expired);
      expect(soon.urgency(today), ItemUrgency.expiringSoon);
      expect(safe.urgency(today), ItemUrgency.safe);

      final sorted = controller.activeItems(now: today);
      expect(sorted.map((i) => i.id).toList(), [expired.id, soon.id, safe.id]);
      expect(scheduled, containsAll([safe.id, soon.id, expired.id]));

      await controller.archiveItem(soon.id);
      expect(cancelled, contains(soon.id));
      expect(controller.activeItems(now: today).map((i) => i.id), isNot(contains(soon.id)));
    });

    test('item notification id is positive and in disjoint namespace', () {
      final id = NotificationService.itemNotificationId('med-123');
      expect(id, greaterThanOrEqualTo(1500000000));
      expect(id, lessThan(1600000000));
    });
  });

  group('BackupService & LocalStore wipe integration', () {
    test('round-trips weights, meals, and items in backup JSON and supports legacy JSON', () async {
      final w = WeightController();
      final m = MealsController();
      final i = ItemsController(
        onSchedule: (_) async {},
        onCancel: (_) async {},
      );
      await w.addWeight(weightKg: 66.6, recordedAt: DateTime(2026, 3, 15));
      await m.addMeal(
        mealType: MealType.lunch,
        description: '牛肉面',
        eatenAt: DateTime(2026, 3, 15, 12, 0),
      );
      await i.addItem(
        category: ItemCategory.electronics,
        name: '键盘',
        expiryDate: DateTime(2027, 3, 15),
      );

      final raw = jsonEncode(BackupService.buildPayloadForTest(const []));
      final parsed = BackupService.parse(raw);
      expect(parsed.weights.single.weightKg, closeTo(66.6, 0.001));
      expect(parsed.meals.single.description, '牛肉面');
      expect(parsed.items.single.name, '键盘');

      // Legacy backup without weights/meals/items still parses cleanly.
      final legacy = BackupService.parse(jsonEncode({
        'app': 'streak',
        'version': 2,
        'habits': [],
        'notes': [
          {'id': 'n1', 'habitId': 'h1', 'date': '2026-03-01', 'text': 'hi'}
        ],
      }));
      expect(legacy.weights, isEmpty);
      expect(legacy.meals, isEmpty);
      expect(legacy.items, isEmpty);

      await LocalStore.wipeContent();
      expect(LocalStore.readWeights(), isEmpty);
      expect(LocalStore.readMeals(), isEmpty);
      expect(LocalStore.readItems(), isEmpty);
    });
  });
}
