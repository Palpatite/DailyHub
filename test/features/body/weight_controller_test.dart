import 'dart:io';

import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/data/weight_entry.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daily_hub_weight_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await LocalStore.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('sorts backdated and same-day weight entries chronologically', () async {
    final controller = WeightController();
    final today = DateTime(2026, 12, 25, 20, 0);
    final twoDaysAgo = DateTime(2026, 12, 23, 8, 0);
    final todayMorning = DateTime(2026, 12, 25, 7, 30);

    await controller.add(weightKg: 69.4, recordedAt: today, note: 'evening');
    await controller.add(weightKg: 70.0, recordedAt: twoDaysAgo);
    await controller.add(weightKg: 69.1, recordedAt: todayMorning);

    expect(controller.entries.map((e) => e.weightKg).toList(), [70.0, 69.1, 69.4]);
    expect(controller.latest?.weightKg, 69.4);
    expect(controller.deltaFromPrevious, closeTo(0.3, 0.001));
  });

  test('filters entries by WeightRange', () async {
    final controller = WeightController();
    final now = DateTime(2026, 12, 25, 12, 0);

    await controller.add(
      weightKg: 72.0,
      recordedAt: now.subtract(const Duration(days: 40)),
    );
    await controller.add(
      weightKg: 70.5,
      recordedAt: now.subtract(const Duration(days: 10)),
    );
    await controller.add(
      weightKg: 69.8,
      recordedAt: now.subtract(const Duration(days: 2)),
    );

    expect(
      controller.entriesForRange(WeightRange.days7, now: now).length,
      1,
    );
    expect(
      controller.entriesForRange(WeightRange.days30, now: now).length,
      2,
    );
    expect(
      controller.entriesForRange(WeightRange.all, now: now).length,
      3,
    );
  });

  test('softDelete hides entry from active list but keeps tombstone in Hive', () async {
    final controller = WeightController();
    final entry = await controller.add(weightKg: 68.5);
    expect(controller.entries, hasLength(1));

    await controller.softDelete(entry.id);

    expect(controller.entries, isEmpty);
    expect(controller.latest, isNull);

    final rawMaps = LocalStore.readBoxMaps(LocalStore.weightsBox);
    expect(rawMaps, hasLength(1));
    expect(rawMaps.first['id'], entry.id);
    expect(rawMaps.first['deletedAt'], isNotNull);
  });
}
