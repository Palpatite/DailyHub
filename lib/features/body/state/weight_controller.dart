import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/services/daily_widget_service.dart';
import 'package:uuid/uuid.dart';

class WeightController extends ChangeNotifier {
  WeightController({List<WeightEntry>? initialEntries, bool persist = true})
      : _persist = persist {
    if (initialEntries != null) {
      _entries = List<WeightEntry>.of(initialEntries);
      _sort();
    } else if (_persist) {
      reload(notify: false);
    }
  }

  static const _uuid = Uuid();
  final bool _persist;
  List<WeightEntry> _entries = [];

  /// Active entries sorted newest first.
  List<WeightEntry> get entries =>
      _entries.where((e) => !e.isDeleted).toList(growable: false);

  WeightEntry? get latest {
    final active = entries;
    return active.isEmpty ? null : active.first;
  }

  WeightEntry? get previous {
    final active = entries;
    return active.length < 2 ? null : active[1];
  }

  /// Returns the latest active weight entry recorded on the same calendar day as [day].
  WeightEntry? latestOnDay(DateTime day) {
    for (final e in entries) {
      if (e.recordedAt.year == day.year &&
          e.recordedAt.month == day.month &&
          e.recordedAt.day == day.day) {
        return e;
      }
    }
    return null;
  }

  double? get deltaFromPrevious {
    final cur = latest;
    final prev = previous;
    if (cur == null || prev == null) return null;
    return cur.weightKg - prev.weightKg;
  }

  /// Active entries within [start, end] inclusive, sorted oldest -> newest for charts.
  List<WeightEntry> inRange(DateTime start, DateTime end) {
    final list = entries
        .where((e) => !e.recordedAt.isBefore(start) && !e.recordedAt.isAfter(end))
        .toList()
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    return list;
  }

  List<WeightEntry> inYear(int year) =>
      inRange(DateTime(year, 1, 1), DateTime(year, 12, 31, 23, 59, 59, 999));

  WeightEntry? latestInYear(int year) {
    final list = inYear(year);
    return list.isEmpty ? null : list.last;
  }

  double? averageInYear(int year) {
    final list = inYear(year);
    if (list.isEmpty) return null;
    final sum = list.fold<double>(0, (acc, e) => acc + e.weightKg);
    return sum / list.length;
  }

  double? minInYear(int year) {
    final list = inYear(year);
    if (list.isEmpty) return null;
    return list.map((e) => e.weightKg).reduce((a, b) => a < b ? a : b);
  }

  double? maxInYear(int year) {
    final list = inYear(year);
    if (list.isEmpty) return null;
    return list.map((e) => e.weightKg).reduce((a, b) => a > b ? a : b);
  }

  /// Map of month (1..12) -> average weight kg for months that have entries.
  Map<int, double> monthlyAverages(int year) {
    final grouped = <int, List<double>>{};
    for (final e in inYear(year)) {
      grouped.putIfAbsent(e.recordedAt.month, () => []).add(e.weightKg);
    }
    return {
      for (final entry in grouped.entries)
        entry.key:
            entry.value.reduce((a, b) => a + b) / entry.value.length,
    };
  }

  /// Map of date-only day -> count of weigh-ins in [year].
  Map<DateTime, int> dailyCountsInYear(int year) {
    final map = <DateTime, int>{};
    for (final e in inYear(year)) {
      final day = DateTime(e.recordedAt.year, e.recordedAt.month, e.recordedAt.day);
      map[day] = (map[day] ?? 0) + 1;
    }
    return map;
  }

  static void _validateWeight(double weightKg) {
    if (!weightKg.isFinite || weightKg <= 0 || weightKg > 500) {
      throw ArgumentError.value(weightKg, 'weightKg', 'Must be in (0, 500]');
    }
  }

  Future<WeightEntry> addWeight({
    required double weightKg,
    DateTime? recordedAt,
    String note = '',
  }) async {
    _validateWeight(weightKg);
    final now = DateTime.now();
    final entry = WeightEntry(
      id: _uuid.v4(),
      recordedAt: recordedAt ?? now,
      weightKg: weightKg,
      note: note.trim(),
      updatedAt: now,
    );
    _entries.add(entry);
    _sort();
    if (_persist) {
      await LocalStore.writeWeight(entry);
      unawaited(DailyWidgetService.syncFromStore());
    }
    notifyListeners();
    return entry;
  }

  Future<void> updateWeight(
    String id, {
    double? weightKg,
    DateTime? recordedAt,
    String? note,
  }) async {
    if (weightKg != null) _validateWeight(weightKg);
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final updated = _entries[idx].copyWith(
      weightKg: weightKg,
      recordedAt: recordedAt,
      note: note?.trim(),
      updatedAt: DateTime.now(),
    );
    _entries[idx] = updated;
    _sort();
    if (_persist) {
      await LocalStore.writeWeight(updated);
      unawaited(DailyWidgetService.syncFromStore());
    }
    notifyListeners();
  }

  Future<void> deleteWeight(String id) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final now = DateTime.now();
    final tombstone = _entries[idx].copyWith(deletedAt: now, updatedAt: now);
    _entries[idx] = tombstone;
    if (_persist) {
      await LocalStore.writeWeight(tombstone);
      unawaited(DailyWidgetService.syncFromStore());
    }
    notifyListeners();
  }

  void reload({bool notify = true}) {
    if (!_persist) return;
    _entries = LocalStore.readWeights();
    _sort();
    if (notify) notifyListeners();
  }

  void _sort() {
    _entries.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
  }
}
