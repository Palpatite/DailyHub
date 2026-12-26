import 'package:streak/features/focus/data/focus_session.dart';
import 'package:streak/features/habits/data/category.dart';
import 'package:streak/features/habits/data/habit.dart';
import 'package:streak/services/folder_sync.dart';

class SyncMerger {
  const SyncMerger._();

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
      if (existing == null || updatedAtOf(incoming).isAfter(updatedAtOf(existing))) {
        map[id] = incoming;
      }
    }
    return map.values.toList();
  }

  static List<Habit> mergeHabits(
    List<Habit> local,
    List<Habit> remote, {
    Map<String, int> localDeleted = const {},
    Map<String, int> remoteDeleted = const {},
  }) {
    final allDeleted = <String, int>{...localDeleted};
    for (final entry in remoteDeleted.entries) {
      final prev = allDeleted[entry.key];
      if (prev == null || entry.value > prev) {
        allDeleted[entry.key] = entry.value;
      }
    }

    final map = <String, Habit>{
      for (final h in local) h.id: h,
    };
    for (final incoming in remote) {
      final existing = map[incoming.id];
      if (existing == null) {
        if (allDeleted.containsKey(incoming.id)) continue;
        map[incoming.id] = incoming;
      } else {
        map[incoming.id] = existing.copyWith(
          completions: FolderSync.mergeCompletions(
            existing.completions,
            incoming.completions,
          ),
          missReasons: {...incoming.missReasons, ...existing.missReasons},
        );
      }
    }
    map.removeWhere((id, _) => allDeleted.containsKey(id));
    return map.values.toList();
  }

  static List<Category> mergeCategories(
    List<Category> local,
    List<Category> remote,
  ) {
    final map = <String, Category>{for (final c in local) c.id: c};
    for (final c in remote) {
      map.putIfAbsent(c.id, () => c);
    }
    return map.values.toList();
  }

  static List<FocusSession> mergeFocus(
    List<FocusSession> local,
    List<FocusSession> remote,
  ) {
    final map = <String, FocusSession>{for (final f in local) f.id: f};
    for (final f in remote) {
      map.putIfAbsent(f.id, () => f);
    }
    return map.values.toList();
  }
}
