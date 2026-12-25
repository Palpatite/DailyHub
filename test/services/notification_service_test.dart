import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:daily_hub/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBackend implements NotificationBackend {
  final Map<int, DateTime> scheduled = {};
  final List<int> cancelled = [];

  @override
  Future<void> init() async {}

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    scheduled[id] = when;
  }

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
    cancelled.add(id);
  }
}

void main() {
  test('schedules reminder at 09:00 for future remindDate and cancels on archive/delete', () async {
    final backend = _FakeBackend();
    final service = NotificationService(backend: backend);
    final now = DateTime(2026, 12, 25, 10, 0);

    final item = TrackedItem(
      id: 'item-1',
      name: '耳机保修',
      category: ItemCategory.electronics,
      expiryDate: DateTime(2027, 2, 10),
      remindDaysBefore: 30,
      updatedAt: 1,
    );

    await service.syncItem(item, now: now);
    final notifId = NotificationService.notificationIdFor(item.id);
    expect(backend.scheduled[notifId], DateTime(2027, 1, 11, 9, 0));

    // Archiving cancels the scheduled notification
    await service.syncItem(item.copyWith(archived: true), now: now);
    expect(backend.scheduled.containsKey(notifId), isFalse);
    expect(backend.cancelled, contains(notifId));
  });

  test('skips scheduling when remindDate is already in the past', () async {
    final backend = _FakeBackend();
    final service = NotificationService(backend: backend);
    final now = DateTime(2026, 12, 25, 10, 0);

    final pastRemind = TrackedItem(
      id: 'item-2',
      name: '感冒药',
      category: ItemCategory.medicine,
      expiryDate: DateTime(2027, 1, 1),
      remindDaysBefore: 30, // remindDate is 2026-12-02 (in the past)
      updatedAt: 1,
    );

    await service.syncItem(pastRemind, now: now);
    expect(backend.scheduled, isEmpty);
  });
}
