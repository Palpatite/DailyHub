class SyncMerger {
  const SyncMerger._();

  static int _updatedAtOf(Map<String, dynamic> map) =>
      ((map['updatedAt'] ?? 0) as num).toInt();

  static List<Map<String, dynamic>> mergeEntityList(
    List<Map<String, dynamic>> local,
    List<Map<String, dynamic>> remote,
  ) {
    final byId = <String, Map<String, dynamic>>{};
    for (final item in remote) {
      final id = item['id'] as String?;
      if (id != null) byId[id] = Map<String, dynamic>.from(item);
    }
    for (final item in local) {
      final id = item['id'] as String?;
      if (id == null) continue;
      final existing = byId[id];
      if (existing == null || _updatedAtOf(item) >= _updatedAtOf(existing)) {
        final merged = Map<String, dynamic>.from(item);
        // Preserve imageRemoteKey from remote if local doesn't have one yet
        if (existing != null &&
            (merged['imageRemoteKey'] == null ||
                (merged['imageRemoteKey'] as String).isEmpty) &&
            existing['imageRemoteKey'] != null) {
          merged['imageRemoteKey'] = existing['imageRemoteKey'];
        }
        byId[id] = merged;
      } else {
        // Remote wins, but preserve device-local image path if present locally
        if ((existing['imageLocalPath'] == null ||
                (existing['imageLocalPath'] as String).isEmpty) &&
            item['imageLocalPath'] != null) {
          existing['imageLocalPath'] = item['imageLocalPath'];
        }
      }
    }
    return byId.values.toList();
  }

  static List<Map<String, dynamic>> mergeHabits(
    List<Map<String, dynamic>> local,
    List<Map<String, dynamic>> remote,
  ) {
    final byId = <String, Map<String, dynamic>>{};
    for (final h in remote) {
      final id = h['id'] as String?;
      if (id != null) byId[id] = _cloneHabit(h);
    }

    for (final h in local) {
      final id = h['id'] as String?;
      if (id == null) continue;
      final existing = byId[id];
      if (existing == null) {
        byId[id] = _cloneHabit(h);
        continue;
      }

      final base = _updatedAtOf(h) >= _updatedAtOf(existing)
          ? _cloneHabit(h)
          : _cloneHabit(existing);

      final mergedCompletions = _mergeCompletions(
        h['completions'] as Map<String, dynamic>? ?? const {},
        existing['completions'] as Map<String, dynamic>? ?? const {},
      );
      base['completions'] = mergedCompletions;
      final maxTs = _updatedAtOf(h) >= _updatedAtOf(existing)
          ? _updatedAtOf(h)
          : _updatedAtOf(existing);
      base['updatedAt'] = maxTs;
      byId[id] = base;
    }

    return byId.values.toList();
  }

  static Map<String, dynamic> _cloneHabit(Map<String, dynamic> raw) {
    final copy = Map<String, dynamic>.from(raw);
    final rawComp = raw['completions'] as Map<String, dynamic>? ?? const {};
    copy['completions'] = {
      for (final e in rawComp.entries)
        if (e.value is Map)
          e.key: Map<String, dynamic>.from(e.value as Map),
    };
    return copy;
  }

  static Map<String, dynamic> _mergeCompletions(
    Map<String, dynamic> localComp,
    Map<String, dynamic> remoteComp,
  ) {
    final result = <String, dynamic>{};
    for (final entry in remoteComp.entries) {
      if (entry.value is Map) {
        result[entry.key] = Map<String, dynamic>.from(entry.value as Map);
      }
    }
    for (final entry in localComp.entries) {
      if (entry.value is! Map) continue;
      final localRec = Map<String, dynamic>.from(entry.value as Map);
      final existing = result[entry.key] as Map<String, dynamic>?;
      if (existing == null ||
          _updatedAtOf(localRec) >= _updatedAtOf(existing)) {
        result[entry.key] = localRec;
      }
    }
    return result;
  }

  static List<Map<String, dynamic>> _extractList(
    Map<String, dynamic> snapshot,
    String key,
  ) {
    final raw = snapshot[key];
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  static Map<String, dynamic> mergeSnapshots(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) {
    return {
      'version': 1,
      'weights': mergeEntityList(
        _extractList(local, 'weights'),
        _extractList(remote, 'weights'),
      ),
      'meals': mergeEntityList(
        _extractList(local, 'meals'),
        _extractList(remote, 'meals'),
      ),
      'habits': mergeHabits(
        _extractList(local, 'habits'),
        _extractList(remote, 'habits'),
      ),
      'items': mergeEntityList(
        _extractList(local, 'items'),
        _extractList(remote, 'items'),
      ),
    };
  }
}
