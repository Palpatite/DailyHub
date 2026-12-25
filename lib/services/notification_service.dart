import 'dart:io';

import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

abstract interface class NotificationBackend {
  Future<void> init();
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  });
  Future<void> cancel(int id);
}

class FlutterNotificationBackend implements NotificationBackend {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  @override
  Future<void> init() async {
    if (_initialized || !Platform.isAndroid) return;
    tz_data.initializeTimeZones();
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(android: androidSettings),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _initialized = true;
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    if (!Platform.isAndroid) return;
    if (!_initialized) await init();
    final scheduled = tz.TZDateTime.from(when, tz.local);
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_hub_expiry',
          '物品到期提醒',
          channelDescription: '电子产品过保与药品临期提前提醒',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (!Platform.isAndroid) return;
    if (!_initialized) await init();
    await _plugin.cancel(id);
  }
}

class NotificationService {
  NotificationService({NotificationBackend? backend})
      : _backend = backend ?? FlutterNotificationBackend();

  final NotificationBackend _backend;

  Future<void> init() => _backend.init();

  static int notificationIdFor(String itemId) {
    var hash = 0x811C9DC5;
    for (final code in itemId.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    return hash;
  }

  Future<void> syncItem(TrackedItem item, {DateTime? now}) async {
    final id = notificationIdFor(item.id);
    if (item.isDeleted || item.archived) {
      await _backend.cancel(id);
      return;
    }

    final current = now ?? DateTime.now();
    final remindAt = item.remindDate;
    if (!remindAt.isAfter(current)) {
      await _backend.cancel(id);
      return;
    }

    final typeLabel =
        item.category == ItemCategory.electronics ? '保修即将到期' : '药品即将临期';
    final dateStr =
        '${item.expiryDate.year}-${item.expiryDate.month.toString().padLeft(2, '0')}-${item.expiryDate.day.toString().padLeft(2, '0')}';
    await _backend.schedule(
      id: id,
      title: '${item.name} · $typeLabel',
      body: '将于 $dateStr 到期（提前 ${item.remindDaysBefore} 天提醒）',
      when: remindAt,
    );
  }

  Future<void> syncAll(Iterable<TrackedItem> items, {DateTime? now}) async {
    for (final item in items) {
      await syncItem(item, now: now);
    }
  }
}
