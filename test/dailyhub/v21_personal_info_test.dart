import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/personal_info/data/personal_info_entry.dart';
import 'package:streak/features/personal_info/state/personal_info_controller.dart';
import 'package:streak/features/personal_info/widgets/personal_info_sheet.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/services/s3/s3_client.dart';
import 'package:streak/services/s3/s3_config.dart';
import 'package:streak/services/s3/sync_service.dart';

class _MemS3 implements S3ObjectStore {
  final Map<String, Uint8List> objects = {};

  @override
  Future<bool> testConnection() async => true;

  @override
  Future<bool> headObject(String key) async => objects.containsKey(key);

  @override
  Future<S3Object?> getObject(String key) async =>
      objects[key] == null ? null : S3Object(bytes: objects[key]!);

  @override
  Future<Uint8List?> getObjectBytes(String key) async => objects[key];

  @override
  Future<void> putObjectBytes(
    String key,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
    String? ifMatch,
  }) async {
    objects[key] = Uint8List.fromList(bytes);
  }

  @override
  void close() {}
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v21_info_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('PersonalInfoEntry model', () {
    test('has 3 groups (address, size, custom) with no medical group and formats copyText', () {
      expect(PersonalInfoGroup.values.length, 3);
      expect(PersonalInfoGroup.address.label, '快递地址');
      expect(PersonalInfoGroup.size.label, '尺码档案');
      expect(PersonalInfoGroup.custom.label, '常用信息');

      final addr = PersonalInfoEntry(
        id: 'a1',
        group: PersonalInfoGroup.address,
        title: '家里',
        recipient: '杨治宇',
        phone: '13800138000',
        detail: '上海市浦东新区张江路 88 号',
        updatedAt: DateTime(2026, 12, 26),
      );
      expect(addr.copyText, '杨治宇 13800138000 上海市浦东新区张江路 88 号');

      final sizeCard = PersonalInfoEntry(
        id: 'sz1',
        group: PersonalInfoGroup.size,
        title: '优衣库 牛仔裤',
        subTag: '裤子',
        specs: const [
          InfoSpecField(label: '尺码', value: '31'),
          InfoSpecField(label: '腰围', value: '79cm'),
          InfoSpecField(label: '裤长', value: '101cm'),
        ],
        note: '微弹修身',
        updatedAt: DateTime(2026, 12, 26),
      );
      final restored = PersonalInfoEntry.fromMap(sizeCard.toMap());
      expect(restored.specs.length, 3);
      expect(restored.specs[1].label, '腰围');
      expect(restored.specs[1].value, '79cm');
      expect(restored.copyText, contains('腰围：79cm'));
    });
  });

  group('PersonalInfoController & S3 sync', () {
    test('persists CRUD, soft-deletes, and syncs through S3 by updatedAt', () async {
      final ctrl = PersonalInfoController();
      final created = await ctrl.addEntry(
        group: PersonalInfoGroup.size,
        title: 'Nike 跑鞋',
        subTag: '鞋子',
        specs: const [
          InfoSpecField(label: 'EU', value: '42.5'),
          InfoSpecField(label: '脚长', value: '265mm'),
        ],
      );
      expect(ctrl.entriesByGroup(PersonalInfoGroup.size).length, 1);

      final s3 = _MemS3();
      final service = SyncService(
        storeFactory: (_) => s3,
        dataDirProvider: () async => tempDir,
      );
      const cfg = S3Config(
        endpoint: 'https://example.cos.ap-shanghai.myqcloud.com',
        bucket: 'example',
        region: 'ap-shanghai',
        accessKeyId: 'AK',
        secretAccessKey: 'SK',
      );
      await service.sync(cfg);
      final stateRaw = utf8.decode(s3.objects['state.json']!);
      expect(stateRaw, contains('Nike 跑鞋'));
      expect(stateRaw, contains('265mm'));

      // Wipe local and pull from S3
      await LocalStore.wipeContent();
      ctrl.reload();
      expect(ctrl.entries, isEmpty);

      await service.sync(cfg);
      ctrl.reload();
      expect(ctrl.entries.length, 1);
      expect(ctrl.entries.single.id, created.id);
      expect(ctrl.entries.single.specs.length, 2);

      // Soft delete locally and verify tombstone propagates through S3
      await ctrl.deleteEntry(created.id);
      expect(ctrl.entries, isEmpty);
      await service.sync(cfg);
      await LocalStore.wipeContent();
      await service.sync(cfg);
      ctrl.reload();
      expect(ctrl.entries, isEmpty);
    });

    testWidgets('PersonalInfoSheet removes custom spec rows without use-after-dispose crash', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsController()),
            ChangeNotifierProvider(
              create: (_) => PersonalInfoController(persist: false),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(const Color(0xFF7C3AED), 0),
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showPersonalInfoSheet(
                    context,
                    initialGroup: PersonalInfoGroup.size,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Add two custom spec rows, then delete the first one (would crash before ObjectKey + deferred dispose fix)
      await tester.tap(find.text('+ 腰围'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ 裤长'));
      await tester.pumpAndSettle();

      final deleteBtns = find.byIcon(LucideIcons.x);
      expect(deleteBtns, findsWidgets);
      await tester.tap(deleteBtns.first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
