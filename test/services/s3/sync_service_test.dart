import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/data/meal_entry.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:daily_hub/features/settings/state/sync_controller.dart';
import 'package:daily_hub/services/s3/s3_client.dart';
import 'package:daily_hub/services/s3/s3_config.dart';
import 'package:daily_hub/services/s3/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeS3Store implements S3ObjectStore {
  final Map<String, Uint8List> objects = {};
  int putCount = 0;
  Duration? delay;

  @override
  Future<void> testConnection() async {}

  @override
  Future<Uint8List?> getObject(String relativeKey) async {
    if (delay != null) await Future<void>.delayed(delay!);
    return objects[relativeKey];
  }

  @override
  Future<void> putObject(
    String relativeKey,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
  }) async {
    if (delay != null) await Future<void>.delayed(delay!);
    putCount++;
    objects[relativeKey] = bytes;
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daily_hub_sync_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await LocalStore.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('SyncService pulls remote snapshot, merges without leaking credentials, and syncs meal images', () async {
    final store = _FakeS3Store();
    // Seed remote with one weight entry from another device
    store.objects['snapshot.json'] = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'version': 1,
          'weights': [
            {
              'id': 'remote-w1',
              'recordedAt': DateTime.utc(2026, 12, 20).millisecondsSinceEpoch,
              'weightKg': 71.2,
              'note': 'from-phone',
              'updatedAt': 5000,
              'deletedAt': null,
            },
          ],
          'meals': [],
          'habits': [],
          'items': [],
        }),
      ),
    );

    // Local device adds a meal with a local photo
    final photoFile = File('${tempDir.path}${Platform.pathSeparator}lunch.jpg');
    await photoFile.writeAsBytes([1, 2, 3, 4]);
    final meals = MealsController();
    final addedMeal = await meals.add(
      mealType: MealType.lunch,
      note: '牛肉面',
      imageLocalPath: photoFile.path,
    );

    final service = SyncService(
      store: store,
      mediaCacheDir: '${tempDir.path}${Platform.pathSeparator}cache_media',
    );
    final result = await service.sync();
    expect(result.succeeded, isTrue);

    // Local Hive now contains remote weight AND uploaded imageRemoteKey
    final weights = WeightController();
    expect(weights.entries.map((e) => e.id), contains('remote-w1'));

    meals.reload();
    expect(meals.entries.first.imageRemoteKey, 'media/${addedMeal.id}.jpg');
    expect(store.objects['media/${addedMeal.id}.jpg'], Uint8List.fromList([1, 2, 3, 4]));

    // Snapshot JSON never contains credentials or device-local paths
    final pushedJson = utf8.decode(store.objects['snapshot.json']!);
    expect(pushedJson, isNot(contains('secretAccessKey')));
    expect(pushedJson, isNot(contains('accessKeyId')));
  });

  test('SyncService prevents concurrent overlapping syncs via in-flight lock', () async {
    final store = _FakeS3Store()..delay = const Duration(milliseconds: 80);
    final service = SyncService(store: store);

    final results = await Future.wait([service.sync(), service.sync()]);
    expect(results.where((r) => r.skipped).length, 1);
    expect(store.putCount, 1);
  });

  test('SyncController persists config and invokes onSynced reload callback', () async {
    final store = _FakeS3Store();
    var reloadCalls = 0;

    final controller = SyncController(
      storeFactory: (_) => store,
      onSynced: () async => reloadCalls++,
    );

    const cfg = S3Config(
      endpoint: 'https://r2.example.com',
      region: 'auto',
      bucket: 'daily-hub',
      accessKeyId: 'AKIA',
      secretAccessKey: 'SECRET',
      autoSyncOnStart: true,
      syncIntervalMinutes: 30,
    );
    await controller.saveConfig(cfg);
    await controller.syncNow();

    expect(controller.state, SyncUiState.success);
    expect(reloadCalls, 1);

    controller.dispose();
  });

  test('SyncService aborts on empty-body or corrupt remote snapshot without overwriting remote', () async {
    final store = _FakeS3Store();
    store.objects['snapshot.json'] = Uint8List(0);

    final service = SyncService(store: store);
    final res1 = await service.sync();
    expect(res1.succeeded, isFalse);
    expect(store.putCount, 0);

    store.objects['snapshot.json'] = Uint8List.fromList(utf8.encode('[]'));
    final res2 = await service.sync();
    expect(res2.succeeded, isFalse);
    expect(store.putCount, 0);
  });

  test('SyncService skips redundant PUT when local and remote snapshots are identical', () async {
    final store = _FakeS3Store();
    final service = SyncService(store: store);

    final first = await service.sync();
    expect(first.succeeded, isTrue);
    expect(store.putCount, 1);

    final second = await service.sync();
    expect(second.succeeded, isTrue);
    expect(store.putCount, 1);
  });
}
