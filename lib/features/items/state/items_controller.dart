import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/services/daily_widget_service.dart';
import 'package:streak/services/notification_service.dart';
import 'package:streak/services/todos_widget_service.dart';
import 'package:uuid/uuid.dart';

typedef ItemScheduleCallback = Future<void> Function(TrackedItem item);
typedef ItemCancelCallback = Future<void> Function(String itemId);

class ItemsController extends ChangeNotifier {
  ItemsController({
    List<TrackedItem>? initialItems,
    bool persist = true,
    ItemScheduleCallback? onSchedule,
    ItemCancelCallback? onCancel,
  })  : _persist = persist,
        _onSchedule = onSchedule ?? NotificationService().scheduleItem,
        _onCancel = onCancel ?? NotificationService().cancelItem {
    if (initialItems != null) {
      _items = List<TrackedItem>.of(initialItems);
    } else if (_persist) {
      reload(notify: false);
    }
  }

  static const _uuid = Uuid();
  final bool _persist;
  final ItemScheduleCallback _onSchedule;
  final ItemCancelCallback _onCancel;
  List<TrackedItem> _items = [];

  List<TrackedItem> get allItems =>
      _items.where((i) => !i.isDeleted).toList(growable: false);

  /// Active (non-archived, non-deleted) items sorted by urgency -> daysRemaining -> name.
  List<TrackedItem> activeItems({ItemCategory? category, DateTime? now}) {
    final ref = now ?? DateTime.now();
    final list = _items.where((i) {
      if (!i.isActive) return false;
      if (category != null && i.category != category) return false;
      return true;
    }).toList();
    list.sort((a, b) {
      final ua = a.urgency(ref).index;
      final ub = b.urgency(ref).index;
      if (ua != ub) return ua.compareTo(ub);
      final da = a.daysRemaining(ref);
      final db = b.daysRemaining(ref);
      if (da != db) return da.compareTo(db);
      return a.name.compareTo(b.name);
    });
    return list;
  }

  Future<TrackedItem> addItem({
    required ItemCategory category,
    required String name,
    required DateTime expiryDate,
    int remindDaysBefore = 30,
    String note = '',
    String storageLocation = '',
    DateTime? openedDate,
    int? paoDays,
    DateTime? purchaseDate,
    String channel = '',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Item name cannot be empty');
    }
    final now = DateTime.now();
    final item = TrackedItem(
      id: _uuid.v4(),
      category: category,
      name: trimmed,
      expiryDate: DateTime(expiryDate.year, expiryDate.month, expiryDate.day),
      remindDaysBefore: remindDaysBefore.clamp(0, 3650),
      note: note.trim(),
      storageLocation: storageLocation.trim(),
      openedDate: openedDate == null
          ? null
          : DateTime(openedDate.year, openedDate.month, openedDate.day),
      paoDays: paoDays != null && paoDays > 0 ? paoDays : null,
      purchaseDate: purchaseDate == null
          ? null
          : DateTime(purchaseDate.year, purchaseDate.month, purchaseDate.day),
      channel: channel.trim(),
      updatedAt: now,
    );
    _items.add(item);
    if (_persist) {
      await LocalStore.writeItem(item);
      unawaited(DailyWidgetService.syncFromStore());
      unawaited(TodosWidgetService.refreshUrgentSummary());
    }
    await _safeSchedule(item);
    notifyListeners();
    return item;
  }

  Future<void> updateItem(TrackedItem updated) async {
    final idx = _items.indexWhere((i) => i.id == updated.id);
    if (idx < 0) return;
    final stamped = updated.copyWith(updatedAt: DateTime.now());
    _items[idx] = stamped;
    if (_persist) {
      await LocalStore.writeItem(stamped);
      unawaited(DailyWidgetService.syncFromStore());
      unawaited(TodosWidgetService.refreshUrgentSummary());
    }
    if (stamped.isActive) {
      await _safeSchedule(stamped);
    } else {
      await _safeCancel(stamped.id);
    }
    notifyListeners();
  }

  Future<void> archiveItem(String id) async {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    final updated = _items[idx].copyWith(
      archived: true,
      updatedAt: DateTime.now(),
    );
    _items[idx] = updated;
    if (_persist) {
      await LocalStore.writeItem(updated);
      unawaited(DailyWidgetService.syncFromStore());
      unawaited(TodosWidgetService.refreshUrgentSummary());
    }
    await _safeCancel(id);
    notifyListeners();
  }

  Future<void> deleteItem(String id) async {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    final now = DateTime.now();
    final tombstone = _items[idx].copyWith(deletedAt: now, updatedAt: now);
    _items[idx] = tombstone;
    if (_persist) {
      await LocalStore.writeItem(tombstone);
      unawaited(DailyWidgetService.syncFromStore());
      unawaited(TodosWidgetService.refreshUrgentSummary());
    }
    await _safeCancel(id);
    notifyListeners();
  }

  Future<void> syncAllNotifications() async {
    for (final item in _items) {
      if (item.isActive) {
        await _safeSchedule(item);
      } else {
        await _safeCancel(item.id);
      }
    }
  }

  Future<void> _safeSchedule(TrackedItem item) async {
    try {
      await _onSchedule(item);
    } catch (e) {
      debugPrint('Failed to schedule item notification ${item.id}: $e');
    }
  }

  Future<void> _safeCancel(String id) async {
    try {
      await _onCancel(id);
    } catch (e) {
      debugPrint('Failed to cancel item notification $id: $e');
    }
  }

  void reload({bool notify = true}) {
    if (!_persist) return;
    _items = LocalStore.readItems();
    if (notify) notifyListeners();
  }
}
