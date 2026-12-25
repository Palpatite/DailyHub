import 'package:daily_hub/core/models/syncable.dart';

class CompletionRecord {
  const CompletionRecord({
    required this.done,
    required this.updatedAt,
  });

  final bool done;
  final int updatedAt;

  Map<String, dynamic> toMap() => {
        'done': done,
        'updatedAt': updatedAt,
      };

  factory CompletionRecord.fromMap(Map<String, dynamic> map) {
    return CompletionRecord(
      done: map['done'] == true,
      updatedAt: (map['updatedAt'] as num).toInt(),
    );
  }
}

class Habit {
  const Habit({
    required this.id,
    required this.name,
    this.icon = 'flame',
    required this.colorValue,
    this.completions = const {},
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final String icon;
  final int colorValue;
  final Map<String, CompletionRecord> completions;
  final bool archived;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  bool isCompletedOn(DateTime day) => completions[dayKeyOf(day)]?.done == true;

  int currentStreak({DateTime? today}) {
    final now = today ?? DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!isCompletedOn(cursor)) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
      if (!isCompletedOn(cursor)) return 0;
    }

    var streak = 0;
    while (isCompletedOn(cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  int bestStreak() {
    final doneDays = <DateTime>[];
    for (final entry in completions.entries) {
      if (!entry.value.done) continue;
      final parsed = _parseDayKey(entry.key);
      if (parsed != null) doneDays.add(parsed);
    }
    if (doneDays.isEmpty) return 0;
    doneDays.sort((a, b) => a.compareTo(b));

    var best = 1;
    var current = 1;
    for (var i = 1; i < doneDays.length; i++) {
      final expectedNext = DateTime(
        doneDays[i - 1].year,
        doneDays[i - 1].month,
        doneDays[i - 1].day + 1,
      );
      if (doneDays[i] == expectedNext) {
        current++;
        if (current > best) best = current;
      } else if (doneDays[i] != doneDays[i - 1]) {
        current = 1;
      }
    }
    return best;
  }

  static DateTime? _parseDayKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  Habit copyWith({
    String? name,
    String? icon,
    int? colorValue,
    Map<String, CompletionRecord>? completions,
    bool? archived,
    int? updatedAt,
    int? deletedAt,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      colorValue: colorValue ?? this.colorValue,
      completions: completions ?? this.completions,
      archived: archived ?? this.archived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'icon': icon,
        'colorValue': colorValue,
        'completions': {
          for (final entry in completions.entries)
            entry.key: entry.value.toMap(),
        },
        'archived': archived,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'deletedAt': deletedAt,
      };

  factory Habit.fromMap(Map<String, dynamic> map) {
    final rawCompletions = map['completions'] as Map<String, dynamic>? ?? {};
    final parsed = <String, CompletionRecord>{};
    for (final entry in rawCompletions.entries) {
      if (entry.value is Map<String, dynamic>) {
        parsed[entry.key] =
            CompletionRecord.fromMap(entry.value as Map<String, dynamic>);
      }
    }
    return Habit(
      id: map['id'] as String,
      name: (map['name'] ?? '') as String,
      icon: (map['icon'] ?? 'flame') as String,
      colorValue: (map['colorValue'] as num).toInt(),
      completions: parsed,
      archived: map['archived'] == true,
      createdAt: (map['createdAt'] as num).toInt(),
      updatedAt: (map['updatedAt'] as num).toInt(),
      deletedAt: (map['deletedAt'] as num?)?.toInt(),
    );
  }
}
