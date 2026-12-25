import 'dart:io';

import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/core/models/syncable.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daily_hub_habits_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await LocalStore.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('currentStreak keeps yesterday streak alive and bestStreak tracks peak', () async {
    final controller = HabitsController();
    final habit = await controller.create(name: '跑步', colorValue: 0xFF002FA7);
    final today = DateTime(2026, 12, 25);

    // Historical 4-day run earlier in December
    await controller.toggleDay(habit.id, DateTime(2026, 12, 1));
    await controller.toggleDay(habit.id, DateTime(2026, 12, 2));
    await controller.toggleDay(habit.id, DateTime(2026, 12, 3));
    await controller.toggleDay(habit.id, DateTime(2026, 12, 4));

    // Active 3-day run ending yesterday (today not yet checked)
    await controller.toggleDay(habit.id, DateTime(2026, 12, 22));
    await controller.toggleDay(habit.id, DateTime(2026, 12, 23));
    await controller.toggleDay(habit.id, DateTime(2026, 12, 24));

    var updated = controller.activeHabits.first;
    expect(updated.currentStreak(today: today), 3);
    expect(updated.bestStreak(), 4);

    // Checking in today extends streak to 4
    await controller.toggleDay(habit.id, today);
    updated = controller.activeHabits.first;
    expect(updated.currentStreak(today: today), 4);

    // Checking a future date with missed days resets currentStreak to 0
    expect(updated.currentStreak(today: DateTime(2026, 12, 27)), 0);
  });

  test('unchecking preserves day key with done=false and newer updatedAt', () async {
    final controller = HabitsController();
    final habit = await controller.create(name: '喝水', colorValue: 0xFF10B981);
    final today = DateTime(2026, 12, 25);
    final key = dayKeyOf(today);

    await controller.toggleDay(habit.id, today);
    final firstRecord = controller.activeHabits.first.completions[key];
    expect(firstRecord, isNotNull);
    expect(firstRecord!.done, isTrue);

    await controller.toggleDay(habit.id, today);
    final secondRecord = controller.activeHabits.first.completions[key];
    expect(secondRecord, isNotNull);
    expect(secondRecord!.done, isFalse);
    expect(secondRecord.updatedAt, greaterThanOrEqualTo(firstRecord.updatedAt));
  });

  test('softDelete hides habit from activeHabits while preserving tombstone', () async {
    final controller = HabitsController();
    final habit = await controller.create(name: '阅读', colorValue: 0xFF7C3AED);

    await controller.softDelete(habit.id);

    expect(controller.activeHabits, isEmpty);
    final raw = LocalStore.readBoxMaps(LocalStore.habitsBox);
    expect(raw, hasLength(1));
    expect(raw.first['deletedAt'], isNotNull);
  });

  test('persists habits and per-day CompletionRecords across restart', () async {
    final controller = HabitsController();
    final habit = await controller.create(name: '拉伸', colorValue: 0xFF002FA7);
    final day = DateTime(2026, 12, 25);
    await controller.toggleDay(habit.id, day);

    await LocalStore.close();
    await LocalStore.initForTest(tempDir.path);

    final reloaded = HabitsController();
    expect(reloaded.activeHabits, hasLength(1));
    expect(reloaded.activeHabits.first.isCompletedOn(day), isTrue);
  });
}
