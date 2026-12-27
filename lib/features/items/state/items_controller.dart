import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/items/data/item_group_category.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/services/daily_widget_service.dart';
import 'package:streak/services/notification_service.dart';
import 'package:streak/services/todos_widget_service.dart';
import 'package:uuid/uuid.dart';

typedef ItemScheduleCallback = Future<void> Function(TrackedItem item);
typedef ItemCancelCallback = Future<void> Function(String itemId);

class SubscriptionCostSummary {
  const SubscriptionCostSummary({
    required this.monthlyEquivalentCny,
    required this.annualFixedCny,
    required this.upcoming30DaysCny,
    required this.oneTimeThisYearCny,
    required this.activeCount,
  });

  final double monthlyEquivalentCny;
  final double annualFixedCny;
  final double upcoming30DaysCny;
  final double oneTimeThisYearCny;
  final int activeCount;
}

class ItemsController extends ChangeNotifier {
  ItemsController({
    List<TrackedItem>? initialItems,
    List<ItemGroupCategory>? initialGroupCategories,
    bool persist = true,
    ItemScheduleCallback? onSchedule,
    ItemCancelCallback? onCancel,
  })  : _persist = persist,
        _onSchedule = onSchedule ?? NotificationService().scheduleItem,
        _onCancel = onCancel ?? NotificationService().cancelItem {
    if (initialGroupCategories != null) {
      _groupCategories = List<ItemGroupCategory>.of(initialGroupCategories);
    }
    if (initialItems != null) {
      _items = List<TrackedItem>.of(initialItems);
      _migrateLegacyTagsSync(persistWrites: false);
    } else if (_persist) {
      reload(notify: false);
    }
  }

  static const itemGridColumnsKey = 'dailyhubItemGridColumns';
  static const archiveRetentionDaysKey = 'dailyhubArchiveRetentionDays';

  static const _uuid = Uuid();
  final bool _persist;
  final ItemScheduleCallback _onSchedule;
  final ItemCancelCallback _onCancel;
  List<TrackedItem> _items = [];
  List<ItemGroupCategory> _groupCategories = [];
  int _gridColumns = 3;
  int _defaultArchiveRetentionDays = 30;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  int get gridColumns => _gridColumns;
  int get defaultArchiveRetentionDays => _defaultArchiveRetentionDays;

  Future<void> setGridColumns(int columns) async {
    final clamped = columns.clamp(1, 5);
    if (_gridColumns == clamped) return;
    _gridColumns = clamped;
    if (_persist) {
      await LocalStore.writeSetting(itemGridColumnsKey, clamped);
    }
    notifyListeners();
  }

  Future<void> setDefaultArchiveRetentionDays(int days) async {
    final clamped = days.clamp(1, 3650);
    if (_defaultArchiveRetentionDays == clamped) return;
    _defaultArchiveRetentionDays = clamped;
    if (_persist) {
      await LocalStore.writeSetting(archiveRetentionDaysKey, clamped);
    }
    notifyListeners();
  }

  List<TrackedItem> get allItems =>
      _items.where((i) => !i.isDeleted).toList(growable: false);

  /// Active custom/migrated categories for a given [scope], sorted by order then name.
  List<ItemGroupCategory> groupCategoriesFor(ItemCategory scope) {
    final list = _groupCategories
        .where((c) => !c.isDeleted && c.scope == scope)
        .toList()
      ..sort((a, b) {
        final o = a.order.compareTo(b.order);
        return o != 0 ? o : a.name.compareTo(b.name);
      });
    return list;
  }

  ItemGroupCategory? groupCategoryByName(ItemCategory scope, String name) {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    for (final c in _groupCategories) {
      if (!c.isDeleted && c.scope == scope && c.name == clean) return c;
    }
    return null;
  }

  Future<ItemGroupCategory> upsertGroupCategory(ItemGroupCategory cat) async {
    final cleanName = cat.name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Category name cannot be empty');
    }
    final existingIdx = _groupCategories.indexWhere((c) => c.id == cat.id);
    String? renamedFrom;
    if (existingIdx >= 0) {
      final prev = _groupCategories[existingIdx];
      // Prevent creating a duplicate active category with the same (scope, name)
      final conflictIdx = _groupCategories.indexWhere(
        (c) =>
            !c.isDeleted &&
            c.id != cat.id &&
            c.scope == prev.scope &&
            c.name == cleanName,
      );
      if (conflictIdx >= 0) {
        return _groupCategories[conflictIdx];
      }
      if (prev.name != cleanName) renamedFrom = prev.name;
      final updated = cat.copyWith(
        scope: prev.scope,
        name: cleanName,
        updatedAt: DateTime.now(),
      );
      _groupCategories[existingIdx] = updated;
      if (_persist) await LocalStore.writeItemCategory(updated);
      if (renamedFrom != null) {
        for (var i = 0; i < _items.length; i++) {
          final item = _items[i];
          if (!item.isDeleted &&
              item.category == prev.scope &&
              item.tag.trim() == renamedFrom) {
            final moved = item.copyWith(tag: cleanName, updatedAt: DateTime.now());
            _items[i] = moved;
            if (_persist) await LocalStore.writeItem(moved);
          }
        }
      }
      _safeNotify();
      return updated;
    }

    // Check by name in same scope to avoid duplicates
    final dupIdx = _groupCategories.indexWhere(
      (c) => !c.isDeleted && c.scope == cat.scope && c.name == cleanName,
    );
    if (dupIdx >= 0) {
      final merged = _groupCategories[dupIdx].copyWith(
        colorValue: cat.colorValue,
        icon: cat.icon,
        updatedAt: DateTime.now(),
      );
      _groupCategories[dupIdx] = merged;
      if (_persist) await LocalStore.writeItemCategory(merged);
      _safeNotify();
      return merged;
    }

    final created = cat.copyWith(
      name: cleanName,
      order: groupCategoriesFor(cat.scope).length,
      updatedAt: DateTime.now(),
    );
    _groupCategories.add(created);
    if (_persist) await LocalStore.writeItemCategory(created);
    _safeNotify();
    return created;
  }

  Future<ItemGroupCategory> ensureGroupCategory(
    ItemCategory scope,
    String name, {
    String? icon,
    int? colorValue,
  }) async {
    final existing = groupCategoryByName(scope, name);
    if (existing != null) return existing;
    final sug = ItemGroupCategory.suggestionsFor(scope)
        .where((s) => s.name == name.trim())
        .firstOrNull;
    return upsertGroupCategory(
      ItemGroupCategory(
        id: _uuid.v4(),
        scope: scope,
        name: name.trim(),
        colorValue:
            colorValue ?? sug?.color ?? ItemGroupCategory.colorForName(name.trim()),
        icon: icon ?? sug?.icon ?? ItemGroupCategory.defaultIconFor(scope),
        order: groupCategoriesFor(scope).length,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> deleteGroupCategory(String id) async {
    final idx = _groupCategories.indexWhere((c) => c.id == id && !c.isDeleted);
    if (idx < 0) return;
    final target = _groupCategories[idx];
    final now = DateTime.now();
    final tombstone = target.copyWith(deletedAt: now, updatedAt: now);
    _groupCategories[idx] = tombstone;
    if (_persist) await LocalStore.writeItemCategory(tombstone);
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (!item.isDeleted &&
          item.category == target.scope &&
          item.tag.trim() == target.name) {
        final cleared = item.copyWith(tag: '', updatedAt: now);
        _items[i] = cleared;
        if (_persist) await LocalStore.writeItem(cleared);
      }
    }
    _safeNotify();
  }

  static String _deterministicCategoryId(ItemCategory scope, String name) {
    final hash = sha256.convert(utf8.encode('${scope.name}:$name')).toString();
    return 'mig_${scope.name}_${hash.substring(0, 16)}';
  }

  /// Automatically migrates any legacy non-empty `TrackedItem.tag` values into
  /// persisted [ItemGroupCategory] records without losing existing groupings.
  /// Uses deterministic IDs across devices, respects tombstones, and writes
  /// quietly to avoid S3 sync feedback loops.
  void _migrateLegacyTagsSync({required bool persistWrites}) {
    final toPersist = <ItemGroupCategory>[];
    for (final item in _items) {
      if (item.isDeleted) continue;
      final name = item.tag.trim();
      if (name.isEmpty) continue;
      final detId = _deterministicCategoryId(item.category, name);
      final alreadyExists = _groupCategories.any(
        (c) =>
            c.id == detId ||
            (c.scope == item.category && c.name == name),
      );
      if (alreadyExists) continue;
      final sug = ItemGroupCategory.suggestionsFor(item.category)
          .where((s) => s.name == name)
          .firstOrNull;
      final created = ItemGroupCategory(
        id: detId,
        scope: item.category,
        name: name,
        colorValue: sug?.color ?? ItemGroupCategory.colorForName(name),
        icon: sug?.icon ?? ItemGroupCategory.defaultIconFor(item.category),
        order: groupCategoriesFor(item.category).length,
        updatedAt: item.updatedAt,
      );
      _groupCategories.add(created);
      toPersist.add(created);
    }
    if (persistWrites && toPersist.isNotEmpty) {
      unawaited(
        LocalStore.quietly(() async {
          for (final cat in toPersist) {
            await LocalStore.writeItemCategory(cat);
          }
        }),
      );
    }
  }

  /// Archived items still within their retention window, sorted by archive time desc.
  List<TrackedItem> archivedItems({DateTime? now}) {
    final ref = now ?? DateTime.now();
    final list = _items
        .where(
          (i) =>
              i.archived &&
              !i.isDeleted &&
              !i.isArchiveExpired(_defaultArchiveRetentionDays, ref),
        )
        .toList();
    list.sort((a, b) {
      final ta = a.archivedAt ?? a.updatedAt;
      final tb = b.archivedAt ?? b.updatedAt;
      return tb.compareTo(ta);
    });
    return list;
  }

  /// Soft-deletes archived items whose retention window has expired.
  Future<int> purgeExpiredArchived({DateTime? now}) async {
    final ref = now ?? DateTime.now();
    final expiredIds = [
      for (final item in _items)
        if (!item.isDeleted &&
            item.isArchiveExpired(_defaultArchiveRetentionDays, ref))
          item.id,
    ];
    if (expiredIds.isEmpty) return 0;
    var purged = 0;
    for (final id in expiredIds) {
      if (_disposed) break;
      final idx = _items.indexWhere((i) => i.id == id);
      if (idx < 0) continue;
      final item = _items[idx];
      if (item.isDeleted ||
          !item.isArchiveExpired(_defaultArchiveRetentionDays, ref)) {
        continue;
      }
      final tombstone = item.copyWith(deletedAt: ref, updatedAt: ref);
      _items[idx] = tombstone;
      if (_persist) {
        await LocalStore.writeItem(tombstone);
      }
      await _safeCancel(item.id);
      purged++;
    }
    if (purged > 0 && !_disposed) {
      if (_persist) {
        unawaited(DailyWidgetService.syncFromStore());
        unawaited(TodosWidgetService.refreshUrgentSummary());
      }
      _safeNotify();
    }
    return purged;
  }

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

  SubscriptionCostSummary subscriptionCostSummary({DateTime? now}) {
    final ref = now ?? DateTime.now();
    final subs = activeItems(category: ItemCategory.subscription, now: ref);
    var monthlyEq = 0.0;
    var upcoming30 = 0.0;
    var oneTimeYear = 0.0;
    for (final s in subs) {
      final cny = s.effectivePriceCny ?? 0.0;
      if (s.billingMode == SubscriptionBillingMode.oneTime) {
        if (s.expiryDate.year == ref.year || s.purchaseDate?.year == ref.year) {
          oneTimeYear += cny;
        }
      } else {
        monthlyEq += s.monthlyEquivalentCny ?? 0.0;
        final days = s.daysRemaining(ref);
        if (days >= 0 && days <= 30) {
          upcoming30 += cny;
        }
      }
    }
    return SubscriptionCostSummary(
      monthlyEquivalentCny: monthlyEq,
      annualFixedCny: monthlyEq * 12.0,
      upcoming30DaysCny: upcoming30,
      oneTimeThisYearCny: oneTimeYear,
      activeCount: subs.length,
    );
  }

  Future<TrackedItem> addItem({
    required ItemCategory category,
    required String name,
    required DateTime expiryDate,
    int? remindDaysBefore,
    String note = '',
    String tag = '',
    String storageLocation = '',
    DateTime? openedDate,
    int? paoDays,
    DateTime? purchaseDate,
    String channel = '',
    int? cycleDays,
    DateTime? lastRenewedDate,
    SubscriptionBillingMode billingMode = SubscriptionBillingMode.monthly,
    int billingIntervalMonths = 1,
    bool autoRenew = false,
    double? price,
    String currency = 'CNY',
    double exchangeRate = 1.0,
    String iconKey = '',
    int? colorValue,
    String photoPath = '',
    String photoHash = '',
    String documentNumber = '',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Item name cannot be empty');
    }
    final now = DateTime.now();
    final lead = (remindDaysBefore ?? category.defaultRemindDays).clamp(0, 3650);
    final item = TrackedItem(
      id: _uuid.v4(),
      category: category,
      name: trimmed,
      expiryDate: DateTime(expiryDate.year, expiryDate.month, expiryDate.day),
      remindDaysBefore: lead,
      note: note.trim(),
      tag: tag.trim(),
      storageLocation: storageLocation.trim(),
      openedDate: openedDate == null
          ? null
          : DateTime(openedDate.year, openedDate.month, openedDate.day),
      paoDays: paoDays != null && paoDays > 0 ? paoDays : null,
      purchaseDate: purchaseDate == null
          ? null
          : DateTime(purchaseDate.year, purchaseDate.month, purchaseDate.day),
      channel: channel.trim(),
      cycleDays: cycleDays != null && cycleDays > 0 ? cycleDays : null,
      lastRenewedDate: lastRenewedDate == null
          ? null
          : DateTime(
              lastRenewedDate.year,
              lastRenewedDate.month,
              lastRenewedDate.day,
            ),
      billingMode: billingMode,
      billingIntervalMonths: billingIntervalMonths.clamp(1, 120),
      autoRenew: autoRenew,
      price: price != null && price.isFinite && price > 0 ? price : null,
      currency: currency.trim().isEmpty ? 'CNY' : currency.trim().toUpperCase(),
      exchangeRate: exchangeRate.isFinite && exchangeRate > 0
          ? exchangeRate.clamp(0.0001, 100000.0)
          : CurrencyPreset.of(currency).defaultRateToCny,
      iconKey: iconKey.trim(),
      colorValue: colorValue,
      photoPath: photoPath.trim(),
      photoHash: photoPath.trim().isEmpty ? '' : photoHash.trim(),
      documentNumber:
          category == ItemCategory.document ? documentNumber.trim() : '',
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

  Future<TrackedItem?> renewItem(String id, {DateTime? at}) async {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0) return null;
    final current = _items[idx];
    if (!current.canRenew) return null;
    final ref = at ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final nextExpiry = current.nextExpiryAfterRenew(today);
    final updated = current.copyWith(
      lastRenewedDate: today,
      expiryDate: nextExpiry,
      updatedAt: DateTime.now(),
    );
    _items[idx] = updated;
    if (_persist) {
      await LocalStore.writeItem(updated);
      unawaited(DailyWidgetService.syncFromStore());
      unawaited(TodosWidgetService.refreshUrgentSummary());
    }
    await _safeSchedule(updated);
    notifyListeners();
    return updated;
  }

  Future<void> updateItem(TrackedItem updated) async {
    final idx = _items.indexWhere((i) => i.id == updated.id);
    if (idx < 0) return;
    final cleanCurrency = updated.currency.trim().isEmpty
        ? 'CNY'
        : updated.currency.trim().toUpperCase();
    final cleanPrice = updated.price != null &&
            updated.price!.isFinite &&
            updated.price! > 0
        ? updated.price
        : null;
    final cleanRate = updated.exchangeRate.isFinite && updated.exchangeRate > 0
        ? updated.exchangeRate.clamp(0.0001, 100000.0)
        : CurrencyPreset.of(cleanCurrency).defaultRateToCny;
    final stamped = updated.copyWith(
      remindDaysBefore: updated.remindDaysBefore.clamp(0, 3650),
      cycleDays: updated.cycleDays != null && updated.cycleDays! > 0
          ? updated.cycleDays!.clamp(1, 3650)
          : null,
      clearCycleDays: updated.cycleDays == null || updated.cycleDays! <= 0,
      billingIntervalMonths: updated.billingIntervalMonths.clamp(1, 120),
      price: cleanPrice,
      clearPrice: cleanPrice == null,
      currency: cleanCurrency,
      exchangeRate: cleanRate,
      iconKey: updated.iconKey.trim(),
      colorValue: updated.colorValue,
      clearColorValue: updated.colorValue == null,
      photoPath: updated.photoPath.trim(),
      photoHash: updated.photoPath.trim().isEmpty ? '' : updated.photoHash.trim(),
      documentNumber: updated.category == ItemCategory.document
          ? updated.documentNumber.trim()
          : '',
      tag: updated.tag.trim(),
      updatedAt: DateTime.now(),
    );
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

  Future<void> archiveItem(String id, {int? retentionDays, DateTime? at}) async {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0 || _items[idx].isDeleted) return;
    final now = at ?? DateTime.now();
    final days = (retentionDays ?? _defaultArchiveRetentionDays).clamp(1, 3650);
    final updated = _items[idx].copyWith(
      archived: true,
      archivedAt: now,
      archiveRetentionDays: days,
      updatedAt: now,
    );
    _items[idx] = updated;
    if (_persist) {
      await LocalStore.writeItem(updated);
      unawaited(DailyWidgetService.syncFromStore());
      unawaited(TodosWidgetService.refreshUrgentSummary());
    }
    await _safeCancel(id);
    _safeNotify();
  }

  Future<void> restoreItem(String id) async {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0 || _items[idx].isDeleted) return;
    final now = DateTime.now();
    final updated = _items[idx].copyWith(
      archived: false,
      clearArchivedAt: true,
      clearArchiveRetentionDays: true,
      updatedAt: now,
    );
    _items[idx] = updated;
    if (_persist) {
      await LocalStore.writeItem(updated);
      unawaited(DailyWidgetService.syncFromStore());
      unawaited(TodosWidgetService.refreshUrgentSummary());
    }
    await _safeSchedule(updated);
    _safeNotify();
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
    _groupCategories = LocalStore.readItemCategories();
    _migrateLegacyTagsSync(persistWrites: true);
    _gridColumns =
        LocalStore.setting(itemGridColumnsKey, 3).clamp(1, 5);
    _defaultArchiveRetentionDays =
        LocalStore.setting(archiveRetentionDaysKey, 30).clamp(1, 3650);
    unawaited(purgeExpiredArchived());
    if (notify) _safeNotify();
  }
}
