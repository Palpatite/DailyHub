import 'package:daily_hub/services/s3/sync_merger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fresh empty local snapshot preserves all remote entities without wiping', () {
    final local = <String, dynamic>{
      'weights': <Map<String, dynamic>>[],
      'meals': <Map<String, dynamic>>[],
      'habits': <Map<String, dynamic>>[],
      'items': <Map<String, dynamic>>[],
    };
    final remote = <String, dynamic>{
      'weights': [
        {'id': 'w1', 'weightKg': 68.5, 'updatedAt': 1000, 'deletedAt': null},
      ],
      'meals': <Map<String, dynamic>>[],
      'habits': <Map<String, dynamic>>[],
      'items': [
        {'id': 'i1', 'name': '耳机', 'updatedAt': 2000, 'deletedAt': null},
      ],
    };

    final merged = SyncMerger.mergeSnapshots(local, remote);
    expect((merged['weights'] as List).length, 1);
    expect((merged['items'] as List).length, 1);
  });

  test('entity merge picks newer updatedAt and propagates soft-delete tombstones', () {
    final local = [
      {'id': 'w1', 'weightKg': 68.5, 'updatedAt': 1000, 'deletedAt': null},
      {'id': 'w2', 'weightKg': 70.0, 'updatedAt': 3000, 'deletedAt': null},
    ];
    final remote = [
      {'id': 'w1', 'weightKg': 68.5, 'updatedAt': 2000, 'deletedAt': 2000},
      {'id': 'w2', 'weightKg': 71.0, 'updatedAt': 2500, 'deletedAt': null},
    ];

    final merged = SyncMerger.mergeEntityList(local, remote);
    final byId = {for (final m in merged) m['id'] as String: m};
    expect(byId['w1']!['deletedAt'], 2000);
    expect(byId['w2']!['weightKg'], 70.0);
  });

  test('habit merge combines concurrent multi-device check-ins and synced unchecks per day', () {
    final local = [
      {
        'id': 'h1',
        'name': '跑步',
        'updatedAt': 2000,
        'deletedAt': null,
        'completions': {
          '2026-12-24': {'done': true, 'updatedAt': 1000},
          '2026-12-25': {'done': true, 'updatedAt': 2000},
        },
      },
    ];
    final remote = [
      {
        'id': 'h1',
        'name': '晨跑',
        'updatedAt': 3000,
        'deletedAt': null,
        'completions': {
          '2026-12-24': {'done': false, 'updatedAt': 2500},
          '2026-12-23': {'done': true, 'updatedAt': 900},
        },
      },
    ];

    final merged = SyncMerger.mergeHabits(local, remote);
    expect(merged, hasLength(1));
    final habit = merged.first;
    expect(habit['name'], '晨跑');
    final completions = habit['completions'] as Map<String, dynamic>;
    expect((completions['2026-12-23'] as Map)['done'], isTrue);
    expect((completions['2026-12-24'] as Map)['done'], isFalse);
    expect((completions['2026-12-25'] as Map)['done'], isTrue);
  });
}
