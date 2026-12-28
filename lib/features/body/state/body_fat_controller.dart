import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:uuid/uuid.dart';

class BodyFatController extends ChangeNotifier {
  BodyFatController({List<BodyFatEntry>? initialEntries, bool persist = true})
      : _persist = persist {
    if (initialEntries != null) {
      _entries = List<BodyFatEntry>.of(initialEntries);
      _sort();
    } else if (_persist) {
      reload(notify: false);
    }
  }

  static const _uuid = Uuid();
  final bool _persist;
  List<BodyFatEntry> _entries = [];
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  /// Active entries sorted newest first.
  List<BodyFatEntry> get entries =>
      _entries.where((e) => !e.isDeleted).toList(growable: false);

  BodyFatEntry? get latest {
    final active = entries;
    return active.isEmpty ? null : active.first;
  }

  BodyFatEntry? get previous {
    final active = entries;
    return active.length < 2 ? null : active[1];
  }

  /// Returns the latest active body-fat entry recorded on the same calendar day as [day].
  BodyFatEntry? latestOnDay(DateTime day) {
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
    return cur.bodyFatPercent - prev.bodyFatPercent;
  }

  /// Active entries within [start, end] inclusive, sorted oldest -> newest.
  List<BodyFatEntry> inRange(DateTime start, DateTime end) {
    final list = entries
        .where((e) => !e.recordedAt.isBefore(start) && !e.recordedAt.isAfter(end))
        .toList()
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    return list;
  }

  List<BodyFatEntry> inYear(int year) =>
      inRange(DateTime(year, 1, 1), DateTime(year, 12, 31, 23, 59, 59, 999));

  BodyFatEntry? latestInYear(int year) {
    final list = inYear(year);
    return list.isEmpty ? null : list.last;
  }

  double? averageInYear(int year) {
    final list = inYear(year);
    if (list.isEmpty) return null;
    final sum = list.fold<double>(0, (acc, e) => acc + e.bodyFatPercent);
    return sum / list.length;
  }

  double? minInYear(int year) {
    final list = inYear(year);
    if (list.isEmpty) return null;
    return list.map((e) => e.bodyFatPercent).reduce((a, b) => a < b ? a : b);
  }

  double? maxInYear(int year) {
    final list = inYear(year);
    if (list.isEmpty) return null;
    return list.map((e) => e.bodyFatPercent).reduce((a, b) => a > b ? a : b);
  }

  Map<int, double> monthlyAverages(int year) {
    final grouped = <int, List<double>>{};
    for (final e in inYear(year)) {
      grouped.putIfAbsent(e.recordedAt.month, () => []).add(e.bodyFatPercent);
    }
    return {
      for (final entry in grouped.entries)
        entry.key: entry.value.reduce((a, b) => a + b) / entry.value.length,
    };
  }

  Map<DateTime, int> dailyCountsInYear(int year) {
    final map = <DateTime, int>{};
    for (final e in inYear(year)) {
      final day = DateTime(e.recordedAt.year, e.recordedAt.month, e.recordedAt.day);
      map[day] = (map[day] ?? 0) + 1;
    }
    return map;
  }

  static void _validate(double pct) {
    if (!pct.isFinite || pct < 1 || pct > 80) {
      throw ArgumentError.value(pct, 'bodyFatPercent', 'Must be in [1, 80]');
    }
  }

  Future<BodyFatEntry> addBodyFat({
    required double bodyFatPercent,
    DateTime? recordedAt,
    String note = '',
  }) async {
    _validate(bodyFatPercent);
    final now = DateTime.now();
    final entry = BodyFatEntry(
      id: _uuid.v4(),
      recordedAt: recordedAt ?? now,
      bodyFatPercent: bodyFatPercent,
      note: note.trim(),
      updatedAt: now,
    );
    _entries.add(entry);
    _sort();
    if (_persist) {
      await LocalStore.writeBodyFat(entry);
    }
    _safeNotify();
    return entry;
  }

  Future<void> updateBodyFat(
    String id, {
    double? bodyFatPercent,
    DateTime? recordedAt,
    String? note,
  }) async {
    if (bodyFatPercent != null) _validate(bodyFatPercent);
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final updated = _entries[idx].copyWith(
      bodyFatPercent: bodyFatPercent,
      recordedAt: recordedAt,
      note: note?.trim(),
      updatedAt: DateTime.now(),
    );
    _entries[idx] = updated;
    _sort();
    if (_persist) {
      await LocalStore.writeBodyFat(updated);
    }
    _safeNotify();
  }

  Future<void> deleteBodyFat(String id) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final now = DateTime.now();
    final tombstone = _entries[idx].copyWith(deletedAt: now, updatedAt: now);
    _entries[idx] = tombstone;
    if (_persist) {
      await LocalStore.writeBodyFat(tombstone);
    }
    _safeNotify();
  }

  void reload({bool notify = true}) {
    if (!_persist) return;
    _entries = LocalStore.readBodyFats();
    _sort();
    if (notify) _safeNotify();
  }

  void _sort() {
    _entries.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
  }
}
