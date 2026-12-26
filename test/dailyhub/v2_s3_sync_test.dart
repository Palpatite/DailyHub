import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/habits/data/completion.dart';
import 'package:streak/features/habits/data/habit.dart';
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
  final Map<String, String> etags = {};
  int putCount = 0;
  int headCount = 0;
  int closeCount = 0;
  bool failNextStatePutWith412 = false;

  @override
  Future<bool> testConnection() async => true;

  @override
  Future<bool> headObject(String key) async {
    headCount++;
    return objects.containsKey(key);
  }

  @override
  Future<S3Object?> getObject(String key) async {
    final data = objects[key];
    if (data == null) return null;
    return S3Object(bytes: data, etag: etags[key]);
  }

  @override
  Future<Uint8List?> getObjectBytes(String key) async => objects[key];

  @override
  Future<void> putObjectBytes(
    String key,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
    String? ifMatch,
  }) async {
    if (key == 'state.json' && failNextStatePutWith412) {
      failNextStatePutWith412 = false;
      throw const S3PreconditionFailedException('412 conflict');
    }
    if (ifMatch != null && etags[key] != null && etags[key] != ifMatch) {
      throw const S3PreconditionFailedException('ETag mismatch');
    }
    putCount++;
    objects[key] = Uint8List.fromList(bytes);
    etags[key] = '"etag-$putCount"';
  }

  @override
  void close() {
    closeCount++;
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

  group('S3Config & SigV4 signing (Tencent COS + UTF-8/RFC3986)', () {
    test('builds Tencent COS endpoint, UTF-8 encodes paths without double-encoding, and excludes secrets', () {
      final url = S3Config.tencentCosEndpoint(
        bucket: 'dailyhub-1251234567',
        region: 'ap-shanghai',
      );
      expect(url, 'https://dailyhub-1251234567.cos.ap-shanghai.myqcloud.com');

      final cfg = S3Config(
        endpoint: '$url?ignored=1',
        bucket: 'dailyhub-1251234567',
        region: 'ap-shanghai',
        accessKeyId: 'AKID_TEST',
        secretAccessKey: 'SECRET_TEST',
        prefix: '每日 记录',
        pathStyle: false,
      );
      final uri = cfg.objectUri('state.json');
      // Must UTF-8 percent-encode Chinese + space cleanly and NEVER double-encode %25
      expect(
        uri.toString(),
        'https://dailyhub-1251234567.cos.ap-shanghai.myqcloud.com/%E6%AF%8F%E6%97%A5%20%E8%AE%B0%E5%BD%95/state.json',
      );
      expect(uri.toString(), isNot(contains('%25')));
      expect(uri.hasQuery, isFalse);

      final signed = S3Signer.signHeaders(
        method: 'PUT',
        uri: uri,
        region: cfg.region,
        accessKeyId: cfg.accessKeyId,
        secretAccessKey: cfg.secretAccessKey,
        payloadBytes: utf8.encode('{}'),
        contentType: 'application/json',
        ifMatch: '"etag-1"',
        now: DateTime.utc(2026, 3, 20, 12, 0, 0),
      );
      expect(
        signed['Authorization'],
        startsWith(
          'AWS4-HMAC-SHA256 Credential=AKID_TEST/20260320/ap-shanghai/s3/aws4_request',
        ),
      );
      expect(signed['Authorization'], contains('if-match'));
      expect(signed['If-Match'], '"etag-1"');

      // Ensure actual S3 config keys are NEVER in backupSettingKeys
      expect(backupSettingKeys, isNot(contains('dailyhubS3Config')));
      expect(backupSettingKeys, isNot(contains('dailyhubS3LastSyncAt')));
    });
  });

  group('SyncMerger & SyncService (data, photos, timestamps, ETag retry)', () {
    test('propagates habit uncheck and metadata edits via change/day timestamps', () {
      final local = Habit(
        id: 'h1',
        name: '晨跑',
        color: const Color(0xFF7C5CFF),
        order: 0,
        createdAt: DateTime(2026, 1, 1),
        completions: const {}, // unchecked locally at T=200
      );
      final remote = Habit(
        id: 'h1',
        name: '晨跑 5km',
        color: const Color(0xFF7C5CFF),
        order: 0,
        createdAt: DateTime(2026, 1, 1),
        completions: {
          '2026-03-20': const Completion(date: '2026-03-20', hour: 7, count: 1),
        },
      );
      final merged = SyncMerger.mergeHabits(
        [local],
        [remote],
        localChanges: const {'h1': 100},
        remoteChanges: const {'h1': 300}, // remote rename is newer
        localDays: const {'h1|2026-03-20': 200}, // local uncheck is newer
        remoteDays: const {'h1|2026-03-20': 150},
      );
      expect(merged.single.name, '晨跑 5km');
      expect(merged.single.completions.containsKey('2026-03-20'), isFalse);
    });

    test('never poisons remote photo object when remote updates a meal photo H1 -> H2', () async {
      final s3 = _FakeS3Client();
      final h1Bytes = Uint8List.fromList([1, 2, 3, 4]);
      final h2Bytes = Uint8List.fromList([9, 8, 7, 6]);
      final h1 = sha256.convert(h1Bytes).toString();
      final h2 = sha256.convert(h2Bytes).toString();
      final mealsDir = Directory('${tempDir.path}/meals')..createSync(recursive: true);
      final localFile = File('${mealsDir.path}/meal_${h1.substring(0, 16)}.jpg')
        ..writeAsBytesSync(h1Bytes);

      final localMeal = MealEntry(
        id: 'm1',
        eatenAt: DateTime(2026, 3, 20, 12, 0),
        mealType: MealType.lunch,
        description: '沙拉',
        calories: 500,
        photoPath: localFile.path,
        photoHash: h1,
        updatedAt: DateTime(2026, 3, 20, 12, 5),
      );
      await LocalStore.writeMeal(localMeal);

      // Remote has newer meal with H2 photo stored in S3
      s3.objects['media/meals/$h2.jpg'] = h2Bytes;
      final remoteMeal = localMeal.copyWith(
        photoPath: '',
        photoHash: h2,
        updatedAt: DateTime(2026, 3, 20, 12, 30),
      );
      s3.objects['state.json'] = Uint8List.fromList(utf8.encode(jsonEncode({
        'meals': [remoteMeal.toMap()],
      })));

      final service = SyncService(
        storeFactory: (_) => s3,
        dataDirProvider: () async => tempDir,
      );
      const cfg = S3Config(
        endpoint: 'https://example.cos.ap-shanghai.myqcloud.com',
        bucket: 'example',
        region: 'ap-shanghai',
        accessKeyId: 'AK',
        secretAccessKey: 'SUPER_SECRET_KEY',
      );

      final report = await service.sync(cfg);
      expect(report.photosDownloaded, 1);
      expect(report.photosUploaded, 0);
      // H2 object on remote must still contain h2Bytes (NOT overwritten by h1Bytes!)
      expect(s3.objects['media/meals/$h2.jpg'], h2Bytes);
      final updated = LocalStore.readMeals().single;
      expect(updated.photoHash, h2);
      expect(File(updated.photoPath).readAsBytesSync(), h2Bytes);
      // Client must be closed after sync
      expect(s3.closeCount, 1);
    });

    test('retries once on ETag 412 conflict, deduplicates photos, and never leaks secrets', () async {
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
      const cfg = S3Config(
        endpoint: 'https://example.cos.ap-shanghai.myqcloud.com',
        bucket: 'example',
        region: 'ap-shanghai',
        accessKeyId: 'AK_SECRET_ID',
        secretAccessKey: 'SK_SECRET_VALUE',
      );

      // Force a 412 conflict on first state.json PUT to verify retry
      s3.failNextStatePutWith412 = true;
      await service.sync(cfg);
      expect(s3.objects.containsKey('media/meals/$hash.jpg'), isTrue);
      expect(s3.objects.containsKey('state.json'), isTrue);
      final stateRaw = utf8.decode(s3.objects['state.json']!);
      expect(stateRaw, isNot(contains('SK_SECRET_VALUE')));
      expect(stateRaw, isNot(contains('AK_SECRET_ID')));
      expect(stateRaw, isNot(contains('mdTodoUri')));
      final putsAfterFirst = s3.putCount;

      // Second sync skips re-uploading the same photo (HEAD hit)
      await service.sync(cfg);
      expect(s3.putCount, putsAfterFirst + 1);

      // Wipe local storage + photo, then sync quietly
      await LocalStore.wipeContent();
      photoFile.deleteSync();
      var onChangedCalls = 0;
      LocalStore.onChanged = () => onChangedCalls++;
      addTearDown(() => LocalStore.onChanged = null);

      await service.sync(cfg);
      final restoredMeals = LocalStore.readMeals();
      expect(restoredMeals.single.calories, 650);
      expect(File(restoredMeals.single.photoPath).readAsBytesSync(), photoBytes);
      expect(onChangedCalls, 0);
    });
  });

  group('SyncController debounce, clearConfig race & dispose safety', () {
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

    test('clearConfig invalidates in-flight sync and dispose never throws', () async {
      final gate = Completer<SyncReport>();
      final controller = SyncController(
        persist: false,
        syncRunner: (_) => gate.future,
      );
      await controller.saveConfig(const S3Config(
        endpoint: 'https://example.cos.ap-shanghai.myqcloud.com',
        bucket: 'example',
        region: 'ap-shanghai',
        accessKeyId: 'AK',
        secretAccessKey: 'SK',
      ));

      final pending = controller.syncNow();
      await controller.clearConfig();
      expect(controller.status, SyncStatus.idle);
      expect(controller.lastSyncAt, isNull);

      gate.complete(const SyncReport(pulled: 1, pushed: 1));
      await pending;
      // Cleared state must NOT be overwritten by stale in-flight completion
      expect(controller.status, SyncStatus.idle);
      expect(controller.lastSyncAt, isNull);

      controller.dispose();
    });
  });
}
