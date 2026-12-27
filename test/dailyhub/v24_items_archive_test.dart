import 'package:flutter_test/flutter_test.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';

void main() {
  group('TrackedItem v2.4 icon, photo, and archive retention', () {
    test('serializes and deserializes iconKey, photo, and archive retention fields', () {
      final archivedAt = DateTime(2026, 12, 1, 10, 30);
      final item = TrackedItem(
        id: 'item-1',
        category: ItemCategory.subscription,
        name: 'Claude Pro',
        expiryDate: DateTime(2027, 1, 1),
        iconKey: 'sparkles',
        photoPath: '/tmp/item_abc.jpg',
        photoHash: 'a' * 64,
        archived: true,
        archivedAt: archivedAt,
        archiveRetentionDays: 14,
        updatedAt: archivedAt,
      );

      final roundTrip = TrackedItem.fromMap(item.toMap());
      expect(roundTrip.iconKey, 'sparkles');
      expect(roundTrip.photoPath, '/tmp/item_abc.jpg');
      expect(roundTrip.photoHash, 'a' * 64);
      expect(roundTrip.archived, isTrue);
      expect(roundTrip.archivedAt, archivedAt);
      expect(roundTrip.archiveRetentionDays, 14);
      expect(SubscriptionBillingMode.monthly.shortLabel, '月订');
      expect(SubscriptionBillingMode.yearly.shortLabel, '年订');
      expect(SubscriptionBillingMode.oneTime.shortLabel, '按量');
    });

    test('archiveItem respects custom retention days, restoreItem recovers, and purge removes expired', () async {
      final scheduled = <String>[];
      final cancelled = <String>[];
      final ctrl = ItemsController(
        initialItems: [],
        persist: false,
        onSchedule: (item) async => scheduled.add(item.id),
        onCancel: (id) async => cancelled.add(id),
      );

      final a = await ctrl.addItem(
        category: ItemCategory.medicine,
        name: '维C',
        expiryDate: DateTime(2027, 6, 1),
        iconKey: '💊',
      );
      final b = await ctrl.addItem(
        category: ItemCategory.electronics,
        name: '耳机',
        expiryDate: DateTime(2027, 6, 1),
      );

      final archiveDay = DateTime(2026, 12, 1);
      await ctrl.archiveItem(a.id, retentionDays: 7, at: archiveDay);
      await ctrl.archiveItem(b.id, retentionDays: 30, at: archiveDay);

      expect(ctrl.activeItems(), isEmpty);
      expect(ctrl.archivedItems(now: DateTime(2026, 12, 5)).length, 2);

      // Day 10: item A (7 days) expired, item B (30 days) still retained
      final day10 = DateTime(2026, 12, 11);
      expect(ctrl.archivedItems(now: day10).map((e) => e.id), [b.id]);

      final purged = await ctrl.purgeExpiredArchived(now: day10);
      expect(purged, 1);
      expect(ctrl.allItems.map((e) => e.id), [b.id]);

      // Restore B -> active again and rescheduled
      await ctrl.restoreItem(b.id);
      expect(ctrl.activeItems().map((e) => e.id), [b.id]);
      expect(ctrl.archivedItems(now: day10), isEmpty);
      expect(scheduled.where((id) => id == b.id).length, 2);
      expect(cancelled.contains(b.id), isTrue);
    });

    test('clamps gridColumns and defaultArchiveRetentionDays', () async {
      final ctrl = ItemsController(initialItems: [], persist: false);
      await ctrl.setGridColumns(9);
      expect(ctrl.gridColumns, 5);
      await ctrl.setGridColumns(0);
      expect(ctrl.gridColumns, 1);
      await ctrl.setDefaultArchiveRetentionDays(90);
      expect(ctrl.defaultArchiveRetentionDays, 90);
      await ctrl.setDefaultArchiveRetentionDays(0);
      expect(ctrl.defaultArchiveRetentionDays, 1);
    });
  });
}
