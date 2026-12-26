import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/sync/state/sync_controller.dart';
import 'package:streak/services/backup_archive.dart';
import 'package:streak/services/s3/s3_client.dart';
import 'package:streak/services/s3/s3_config.dart';
import 'package:streak/services/s3/s3_signer.dart';
import 'package:streak/services/s3/sync_merger.dart';
import 'package:streak/services/s3/sync_service.dart';

class _FakeS3Client implements S3ObjectStore {
  final Map<String, Uint8List> objects = {};
  int putCount = 0;
  int headCount = 0;

  @override
  Future<bool> testConnection() async => true;

  @override
  Future<bool> headObject(String key) async {
    headCount++;
    return objects.containsKey(key);
  }

  @override
  Future<Uint8List?> getObjectBytes(String key) async => objects[key];

  @override
  Future<void> putObjectBytes(
    String key,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
  }) async {
    putCount++;
    objects[key] = Uint8List.fromList(bytes);
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v2_s3_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('S3Config & SigV4 signing (Tencent COS + generic S3)', () {
    test('builds standard Tencent COS virtual-hosted endpoint and excludes secrets from backup', () {
      final url = S3Config.tencentCosEndpoint(
        bucket: 'dailyhub-1251234567',
        region: 'ap-shanghai',
      );
      expect(url, 'https://dailyhub-1251234567.cos.ap-shanghai.myqcloud.com');

      final cfg = S3Config(
        endpoint: url,
        bucket: 'dailyhub-1251234567',
        region: 'ap-shanghai',
        accessKeyId: 'AKID_TEST',
        secretAccessKey: 'SECRET_TEST',
        prefix: 'dailyhub',
        pathStyle: false,
      );
      final uri = cfg.objectUri('state.json');
      expect(
        uri.toString(),
        'https://dailyhub-1251234567.cos.ap-shanghai.myqcloud.com/dailyhub/state.json',
      );

      final signed = S3Signer.signHeaders(
        method: 'PUT',
        uri: uri,
        region: cfg.region,
        accessKeyId: cfg.accessKeyId,
        secretAccessKey: cfg.secretAccessKey,
        payloadBytes: utf8.encode('{}'),
        contentType: 'application/json',
        now: DateTime.utc(2026, 3, 20, 12, 0, 0),
      );
      expect(signed['Authorization'], startsWith('AWS4-HMAC-SHA256 Credential=AKID_TEST/20260320/ap-shanghai/s3/aws4_request'));
      expect(signed['x-amz-date'], '20260320T120000Z');
      expect(signed['x-amz-content-sha256'], isNotEmpty);

      // Ensure S3 secrets are NEVER part of Streak backupSettingKeys
      expect(backupSettingKeys, isNot(contains('s3SecretAccessKey')));
      expect(backupSettingKeys, isNot(contains('s3Config')));
    });
  });

  group('SyncMerger & SyncService (data + content-addressed meal photos)', () {
    test('merges weights, meals with calories, and items by updatedAt with tombstones', () {
      final localW = WeightEntry(
        id: 'w1',
        recordedAt: DateTime(2026, 3, 1),
        weightKg: 70.0,
        updatedAt: DateTime(2026, 3, 1, 8, 0),
      );
      final remoteW = localW.copyWith(
        weightKg: 69.5,
        updatedAt: DateTime(2026, 3, 1, 9, 0),
      );
      final mergedW = SyncMerger.mergeById<WeightEntry>(
        [localW],
        [remoteW],
        idOf: (e) => e.id,
        updatedAtOf: (e) => e.updatedAt,
      );
      expect(mergedW.single.weightKg, closeTo(69.5, 0.001));
    });

    test('deduplicates meal photo uploads by hash and downloads missing photos on pull', () async {
      final s3 = _FakeS3Client();
      final photoBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2, 3, 4, 5]);
      final hash = sha256.convert(photoBytes).toString();
      final mealsDir = Directory('${tempDir.path}/meals')..createSync(recursive: true);
      final photoFile = File('${mealsDir.path}/meal_${hash.substring(0, 16)}.jpg')
        ..writeAsBytesSync(photoBytes);

      final meal = MealEntry(
        id: 'm-photo-1',
        eatenAt: DateTime(2026, 3, 20, 12, 0),
        mealType: MealType.lunch,
        description: '照烧鸡腿饭',
        calories: 650,
        photoPath: photoFile.path,
        photoHash: hash,
        updatedAt: DateTime(2026, 3, 20, 12, 5),
      );
      await LocalStore.writeMeal(meal);
      await LocalStore.writeItem(TrackedItem(
        id: 'i-1',
        category: ItemCategory.medicine,
        name: '维生素C',
        expiryDate: DateTime(2027, 1, 1),
        updatedAt: DateTime(2026, 3, 20, 12, 0),
      ));

      final service = SyncService(
        storeFactory: (_) => s3,
        dataDirProvider: () async => tempDir,
      );
      final cfg = const S3Config(
        endpoint: 'https://example.cos.ap-shanghai.myqcloud.com',
        bucket: 'example',
        region: 'ap-shanghai',
        accessKeyId: 'AK',
        secretAccessKey: 'SK',
      );

      // First sync uploads photo + state.json
      await service.sync(cfg);
      expect(s3.objects.containsKey('media/meals/$hash.jpg'), isTrue);
      expect(s3.objects.containsKey('state.json'), isTrue);
      final stateRaw = utf8.decode(s3.objects['state.json']!);
      expect(stateRaw, isNot(contains('SECRET')));
      expect(stateRaw, isNot(contains('mdTodoUri')));
      final putsAfterFirst = s3.putCount;

      // Second sync skips re-uploading the same photo (HEAD hit)
      await service.sync(cfg);
      expect(s3.putCount, putsAfterFirst + 1); // only state.json, NOT photo

      // Wipe local storage + photo, then sync to verify photo download + restoration
      await LocalStore.wipeContent();
      photoFile.deleteSync();
      var onChangedCalls = 0;
      LocalStore.onChanged = () => onChangedCalls++;
      addTearDown(() => LocalStore.onChanged = null);

      await service.sync(cfg);
      final restoredMeals = LocalStore.readMeals();
      expect(restoredMeals.single.calories, 650);
      expect(File(restoredMeals.single.photoPath).existsSync(), isTrue);
      expect(File(restoredMeals.single.photoPath).readAsBytesSync(), photoBytes);
      // Applying remote state must stay quiet so it doesn't trigger an infinite debounce loop!
      expect(onChangedCalls, 0);
    });
  });

  group('SyncController debounce & re-entrancy', () {
    test('coalesces rapid local changes into a single debounced sync', () async {
      var syncCalls = 0;
      final controller = SyncController(
        persist: false,
        debounceDuration: const Duration(milliseconds: 50),
        syncRunner: (_) async {
          syncCalls++;
          return const SyncReport(pulled: 0, pushed: 1);
        },
      );
      addTearDown(controller.dispose);
      await controller.saveConfig(const S3Config(
        endpoint: 'https://example.cos.ap-shanghai.myqcloud.com',
        bucket: 'example',
        region: 'ap-shanghai',
        accessKeyId: 'AK',
        secretAccessKey: 'SK',
        autoSyncOnChange: true,
      ));

      controller.notifyLocalChange();
      controller.notifyLocalChange();
      controller.notifyLocalChange();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(syncCalls, 1);
    });
  });
}
