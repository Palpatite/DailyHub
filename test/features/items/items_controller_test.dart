import 'dart:io';

import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:daily_hub/features/items/state/items_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daily_hub_items_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await LocalStore.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('computes calendar-day daysRemaining and ExpiryStatus accurately', () async {
    final todayLate = DateTime(2026, 12, 25, 23, 59);
    final tomorrowEarly = DateTime(2026, 12, 26, 0, 1);

    final item = TrackedItem(
      id: 'i1',
      name: '布洛芬',
      category: ItemCategory.medicine,
      expiryDate: tomorrowEarly,
      remindDaysBefore: 30,
      updatedAt: 1,
    );

    expect(item.daysRemaining(today: todayLate), 1);
    expect(item.status(today: todayLate), ExpiryStatus.expiringSoon);
  });

  test('sorts by urgency ascending and filters urgent/archived/deleted items', () async {
    final controller = ItemsController();
    final today = DateTime(2026, 12, 25);

    final safe = await controller.add(
      name: 'MacBook Pro',
      category: ItemCategory.electronics,
      expiryDate: DateTime(2027, 6, 1),
      remindDaysBefore: 30,
    );
    final expiring = await controller.add(
      name: '感冒灵',
      category: ItemCategory.medicine,
      expiryDate: DateTime(2027, 1, 5),
      remindDaysBefore: 30,
    );
    final expired = await controller.add(
      name: '耳机保修',
      category: ItemCategory.electronics,
      expiryDate: DateTime(2026, 12, 20),
      remindDaysBefore: 30,
    );

    expect(
      controller.activeItems.map((i) => i.id).toList(),
      [expired.id, expiring.id, safe.id],
    );
    expect(
      controller.urgentItems(today: today).map((i) => i.id).toList(),
      [expired.id, expiring.id],
    );

    await controller.archive(expired.id);
    expect(
      controller.urgentItems(today: today).map((i) => i.id).toList(),
      [expiring.id],
    );

    await controller.softDelete(expiring.id);
    expect(controller.urgentItems(today: today), isEmpty);

    final raw = LocalStore.readBoxMaps(LocalStore.itemsBox);
    expect(raw.where((m) => m['id'] == expiring.id).first['deletedAt'], isNotNull);
  });

  test('persists TrackedItem across LocalStore close and reopen', () async {
    final controller = ItemsController();
    final added = await controller.add(
      name: '维生素D',
      category: ItemCategory.medicine,
      expiryDate: DateTime(2027, 3, 15),
      remindDaysBefore: 14,
      note: '客厅抽屉',
    );

    await LocalStore.close();
    await LocalStore.initForTest(tempDir.path);

    final reloaded = ItemsController();
    expect(reloaded.activeItems, hasLength(1));
    expect(reloaded.activeItems.first.id, added.id);
    expect(reloaded.activeItems.first.note, '客厅抽屉');
    expect(reloaded.activeItems.first.remindDaysBefore, 14);
  });

  test('activeItems sorts expiringSoon before safe even if safe has earlier expiryDate', () async {
    final controller = ItemsController();
    final today = DateTime(2026, 12, 25);

    final safeEarlier = await controller.add(
      name: '短提醒安全项',
      category: ItemCategory.electronics,
      expiryDate: DateTime(2027, 1, 4), // 10 days left, remind 7 -> safe
      remindDaysBefore: 7,
    );
    final expiringLater = await controller.add(
      name: '长提醒临期项',
      category: ItemCategory.medicine,
      expiryDate: DateTime(2027, 1, 9), // 15 days left, remind 30 -> expiringSoon
      remindDaysBefore: 30,
    );

    expect(
      controller.sortedActiveItems(today: today).map((i) => i.id).toList(),
      [expiringLater.id, safeEarlier.id],
    );
  });

  test('reload invokes onReloaded with all items including tombstones', () async {
    var syncedCount = 0;
    final controller = ItemsController(
      onReloaded: (all) async {
        syncedCount = all.length;
      },
    );
    final item = await controller.add(
      name: '耳机',
      category: ItemCategory.electronics,
      expiryDate: DateTime(2027, 5, 1),
    );
    await controller.softDelete(item.id);

    await controller.reload();
    expect(syncedCount, 1);
    expect(controller.allItems, hasLength(1));
  });
}
