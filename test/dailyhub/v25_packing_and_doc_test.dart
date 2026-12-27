import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/core/utils/biometric_guard.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/packing/data/packing_list.dart';
import 'package:streak/features/packing/state/packing_lists_controller.dart';
import 'package:streak/features/settings/pages/about_page.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/todos/pages/todos_page.dart';
import 'package:streak/features/todos/state/markdown_todos_controller.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v25_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDownAll(() async {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  tearDown(() {
    BiometricGuard.testOverride = null;
  });

  group('Document number & biometric guard', () {
    test('TrackedItem persists documentNumber and exposes hasDocumentNumber', () {
      final doc = TrackedItem(
        id: 'd1',
        category: ItemCategory.document,
        name: '护照',
        expiryDate: DateTime(2032, 5, 1),
        documentNumber: 'E12345678',
        updatedAt: DateTime(2026, 12, 27),
      );
      final roundTrip = TrackedItem.fromMap(doc.toMap());
      expect(roundTrip.documentNumber, 'E12345678');
      expect(roundTrip.hasDocumentNumber, isTrue);

      final nonDoc = roundTrip.copyWith(category: ItemCategory.medicine);
      expect(nonDoc.hasDocumentNumber, isFalse);
    });

    test('BiometricGuard.verify respects override result', () async {
      BiometricGuard.testOverride = (_) async => false;
      expect(await BiometricGuard.verify('test'), isFalse);

      BiometricGuard.testOverride = (_) async => true;
      expect(await BiometricGuard.verify('test'), isTrue);
    });
  });

  group('PackingList & PackingListsController', () {
    test('create, add, toggle, resetChecks, duplicateList, and deleteList', () async {
      final ctrl = PackingListsController(initialLists: [], persist: false);
      final list = await ctrl.createList('周末短途');
      expect(ctrl.lists.length, 1);

      final i1 = await ctrl.addItem(list.id, name: '身份证', group: '证件');
      final i2 = await ctrl.addItem(list.id, name: '充电宝', group: '电子', quantity: 2);
      expect(i1, isNotNull);
      expect(i2, isNotNull);

      await ctrl.toggleItem(list.id, i1!.id);
      var current = ctrl.byId(list.id)!;
      expect(current.packedCount, 1);
      expect(current.totalCount, 2);
      expect(current.isAllPacked, isFalse);

      // Duplicate resets all packed states to false
      final copy = await ctrl.duplicateList(list.id, newTitle: '出差清单');
      expect(copy, isNotNull);
      expect(copy!.packedCount, 0);
      expect(copy.totalCount, 2);

      // Reset checks
      await ctrl.resetChecks(list.id);
      expect(ctrl.byId(list.id)!.packedCount, 0);

      // Round-trip serialization
      final map = ctrl.byId(list.id)!.toMap();
      final decoded = PackingList.fromMap(map);
      expect(decoded.title, '周末短途');
      expect(decoded.items.length, 2);
      expect(decoded.items[1].quantity, 2);

      // Soft delete
      await ctrl.deleteList(list.id);
      expect(ctrl.lists.map((l) => l.id), [copy.id]);
    });
  });

  group('v2.5 UI verification', () {
    testWidgets('AboutPage displays DailyHub and omits Streak/InlitX branding', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => SettingsController(),
          child: MaterialApp(
            theme: AppTheme.light(const Color(0xFF7C3AED), 0),
            home: const AboutPage(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(find.text('DailyHub'), findsOneWidget);
      expect(find.text('Streak'), findsNothing);
      expect(find.textContaining('InlitX'), findsNothing);
    });

    testWidgets('TodosPage switches to 清单 tab and toggles packing item', (tester) async {
      final packingCtrl = PackingListsController(
        persist: false,
        initialLists: [
          PackingList(
            id: 'p1',
            title: '川西自驾',
            items: const [
              PackingItem(id: 'pi1', name: '冲锋衣', group: '衣物'),
              PackingItem(id: 'pi2', name: '墨镜', group: '衣物'),
            ],
            updatedAt: DateTime(2026, 12, 27),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsController()),
            ChangeNotifierProvider(
              create: (_) => MarkdownTodosController(persistHandle: false),
            ),
            ChangeNotifierProvider(
              create: (_) => ItemsController(
                persist: false,
                onSchedule: (_) async {},
                onCancel: (_) async {},
              ),
            ),
            ChangeNotifierProvider.value(value: packingCtrl),
          ],
          child: MaterialApp(
            theme: AppTheme.light(const Color(0xFF7C3AED), 0),
            home: const TodosPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('清单 (1)'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('冲锋衣'), findsOneWidget);
      expect(find.text('0/2'), findsWidgets);

      await tester.tap(find.text('冲锋衣'));
      await tester.pumpAndSettle();
      expect(packingCtrl.byId('p1')!.packedCount, 1);
    });
  });
}
