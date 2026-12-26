import 'package:streak/features/focus/data/focus_session.dart';
import 'package:streak/features/habits/data/category.dart';
import 'package:streak/features/habits/data/completion.dart';
import 'package:streak/features/habits/data/habit.dart';
import 'package:streak/services/folder_sync.dart';

class SyncMerger {
  const SyncMerger._();

  static Map<String, int> mergeStamps(
    Map<String, int> local,
    Map<String, int> remote,
  ) {
    final out = <String, int>{...local};
    for (final entry in remote.entries) {
      final prev = out[entry.key];
      if (prev == null || entry.value > prev) {
        out[entry.key] = entry.value;
      }
    }
    return out;
  }

  static List<T> mergeById<T>(
    List<T> local,
    List<T> remote, {
    required String Function(T) idOf,
    required DateTime Function(T) updatedAtOf,
  }) {
    final map = <String, T>{
      for (final item in local) idOf(item): item,
    };
    for (final incoming in remote) {
      final id = idOf(incoming);
      final existing = map[id];
      if (existing == null ||
          updatedAtOf(incoming).isAfter(updatedAtOf(existing))) {
        map[id] = incoming;
      }
    }
    return map.values.toList();
  }

  static List<Habit> mergeHabits(
    List<Habit> local,
    List<Habit> remote, {
    Map<String, int> localChanges = const {},
    Map<String, int> remoteChanges = const {},
    Map<String, int> localDays = const {},
    Map<String, int> remoteDays = const {},
    Map<String, int> localDeleted = const {},
    Map<String, int> remoteDeleted = const {},
  }) {
    final allDeleted = mergeStamps(localDeleted, remoteDeleted);
    final allChanges = mergeStamps(localChanges, remoteChanges);

    bool isDeleted(String id) {
      final delAt = allDeleted[id];
      if (delAt == null) return false;
      final chAt = allChanges[id];
      return chAt == null || delAt >= chAt;
    }

    final map = <String, Habit>{
      for (final h in local) h.id: h,
    };
    for (final incoming in remote) {
      final existing = map[incoming.id];
      if (existing == null) {
        if (isDeleted(incoming.id)) continue;
        map[incoming.id] = incoming;
      } else {
        final localTs = localChanges[incoming.id] ?? 0;
        final remoteTs = remoteChanges[incoming.id] ?? 0;
        final base = remoteTs > localTs ? incoming : existing;

        final mergedCompletions = _mergeCompletionsWithStamps(
          habitId: incoming.id,
          local: existing.completions,
          remote: incoming.completions,
          localDays: localDays,
          remoteDays: remoteDays,
        );
        final mergedMiss = remoteTs > localTs
            ? {...existing.missReasons, ...incoming.missReasons}
            : {...incoming.missReasons, ...existing.missReasons};

        map[incoming.id] = base.copyWith(
          completions: mergedCompletions,
          missReasons: mergedMiss,
        );
      }
    }
    map.removeWhere((id, _) => isDeleted(id));
    return map.values.toList();
  }

  static Map<String, Completion> _mergeCompletionsWithStamps({
    required String habitId,
    required Map<String, Completion> local,
    required Map<String, Completion> remote,
    required Map<String, int> localDays,
    required Map<String, int> remoteDays,
  }) {
    final allDays = <String>{...local.keys, ...remote.keys};
    final out = <String, Completion>{};
    for (final day in allDays) {
      final key = '$habitId|$day';
      final lTs = localDays[key] ?? 0;
      final rTs = remoteDays[key] ?? 0;
      final lVal = local[day];
      final rVal = remote[day];
      if (lTs > rTs) {
        if (lVal != null) out[day] = lVal;
      } else if (rTs > lTs) {
        if (rVal != null) out[day] = rVal;
      } else {
        final fallback = FolderSync.mergeCompletions(
          {if (lVal != null) day: lVal},
          {if (rVal != null) day: rVal},
        );
        final merged = fallback[day];
        if (merged != null) out[day] = merged;
      }
    }
    return out;
  }

  static List<Category> mergeCategories(
    List<Category> local,
    List<Category> remote, {
    Map<String, int> localChanges = const {},
    Map<String, int> remoteChanges = const {},
    Map<String, int> localDeleted = const {},
    Map<String, int> remoteDeleted = const {},
  }) {
    final allDeleted = mergeStamps(localDeleted, remoteDeleted);
    final allChanges = mergeStamps(localChanges, remoteChanges);
    bool isDeleted(String id) {
      final delAt = allDeleted[id];
      if (delAt == null) return false;
      final chAt = allChanges[id];
      return chAt == null || delAt >= chAt;
    }

    final map = <String, Category>{for (final c in local) c.id: c};
    for (final c in remote) {
      final existing = map[c.id];
      if (existing == null) {
        if (!isDeleted(c.id)) map[c.id] = c;
      } else if ((remoteChanges[c.id] ?? 0) > (localChanges[c.id] ?? 0)) {
        map[c.id] = c;
      }
    }
    map.removeWhere((id, _) => isDeleted(id));
    return map.values.toList();
  }

  static List<FocusSession> mergeFocus(
    List<FocusSession> local,
    List<FocusSession> remote, {
    Map<String, int> localDeleted = const {},
    Map<String, int> remoteDeleted = const {},
  }) {
    final allDeleted = mergeStamps(localDeleted, remoteDeleted);
    final map = <String, FocusSession>{for (final f in local) f.id: f};
    for (final f in remote) {
      if (!allDeleted.containsKey(f.id)) {
        map.putIfAbsent(f.id, () => f);
      }
    }
    map.removeWhere((id, _) => allDeleted.containsKey(id));
    return map.values.toList();
  }
}
