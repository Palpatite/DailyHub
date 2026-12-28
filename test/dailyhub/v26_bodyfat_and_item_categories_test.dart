import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/items/data/item_group_category.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/statistics/widgets/body_combined_stats_view.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v26_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDownAll(() async {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('BodyFatEntry & BodyFatController', () {
    test('adds, updates, deletes, and computes year stats', () async {
      final ctrl = BodyFatController(initialEntries: [], persist: false);
      final e1 = await ctrl.addBodyFat(
        bodyFatPercent: 20.5,
        recordedAt: DateTime(2026, 6, 1),
      );
      final e2 = await ctrl.addBodyFat(
        bodyFatPercent: 18.5,
        recordedAt: DateTime(2026, 7, 1),
      );

      expect(ctrl.latest?.id, e2.id);
      expect(ctrl.deltaFromPrevious, closeTo(-2.0, 0.001));
      expect(ctrl.averageInYear(2026), closeTo(19.5, 0.001));
      expect(ctrl.minInYear(2026), closeTo(18.5, 0.001));
      expect(ctrl.maxInYear(2026), closeTo(20.5, 0.001));

      final rt = BodyFatEntry.fromMap(e1.toMap());
      expect(rt.bodyFatPercent, 20.5);

      await ctrl.deleteBodyFat(e1.id);
      expect(ctrl.entries.length, 1);

      expect(
        () => ctrl.addBodyFat(bodyFatPercent: 95),
        throwsArgumentError,
      );
    });
  });

  group('ItemGroupCategory & legacy tag migration', () {
    test('auto-migrates legacy TrackedItem.tag into ItemGroupCategory and supports rename/delete', () async {
      final legacyItem = TrackedItem(
        id: 'legacy-1',
        category: ItemCategory.subscription,
        name: 'Cursor Pro',
        expiryDate: DateTime(2027, 2, 1),
        tag: 'AI工具',
        colorValue: 0xFF0EA5E9,
        updatedAt: DateTime(2026, 12, 27),
      );
      final rt = TrackedItem.fromMap(legacyItem.toMap());
      expect(rt.colorValue, 0xFF0EA5E9);

      final ctrl = ItemsController(
        initialItems: [legacyItem],
        persist: false,
        onSchedule: (_) async {},
        onCancel: (_) async {},
      );

      final cats = ctrl.groupCategoriesFor(ItemCategory.subscription);
      expect(cats.length, 1);
      expect(cats.first.name, 'AI工具');

      // Renaming category updates item.tag seamlessly
      await ctrl.upsertGroupCategory(cats.first.copyWith(name: 'AI服务'));
      expect(ctrl.allItems.first.tag, 'AI服务');
      expect(
        ctrl.groupCategoryByName(ItemCategory.subscription, 'AI服务'),
        isNotNull,
      );

      // Deleting category clears item.tag (moves to ungrouped)
      await ctrl.deleteGroupCategory(cats.first.id);
      expect(ctrl.groupCategoriesFor(ItemCategory.subscription), isEmpty);
      expect(ctrl.allItems.first.tag, isEmpty);
    });

    test('ItemGroupCategory serializes round-trip', () {
      final cat = ItemGroupCategory(
        id: 'c1',
        scope: ItemCategory.medicine,
        name: '常备药',
        colorValue: 0xFFEF4444,
        icon: 'pill',
        order: 1,
        updatedAt: DateTime(2026, 12, 28),
      );
      final rt = ItemGroupCategory.fromMap(cat.toMap());
      expect(rt.name, '常备药');
      expect(rt.colorValue, 0xFFEF4444);
      expect(rt.icon, 'pill');
      expect(rt.scope, ItemCategory.medicine);
    });
  });

  group('BodyCombinedStatsView dual-axis chart', () {
    testWidgets('renders latest weight, body fat, lean/fat mass, and dual-axis chart', (tester) async {
      final weightCtrl = WeightController(
        persist: false,
        initialEntries: [
          WeightEntry(
            id: 'w1',
            recordedAt: DateTime(2026, 6, 1),
            weightKg: 72.0,
            updatedAt: DateTime(2026, 6, 1),
          ),
          WeightEntry(
            id: 'w2',
            recordedAt: DateTime(2026, 7, 1),
            weightKg: 70.0,
            updatedAt: DateTime(2026, 7, 1),
          ),
        ],
      );
      final bfCtrl = BodyFatController(
        persist: false,
        initialEntries: [
          BodyFatEntry(
            id: 'b1',
            recordedAt: DateTime(2026, 6, 1),
            bodyFatPercent: 22.0,
            updatedAt: DateTime(2026, 6, 1),
          ),
          BodyFatEntry(
            id: 'b2',
            recordedAt: DateTime(2026, 7, 1),
            bodyFatPercent: 20.0,
            updatedAt: DateTime(2026, 7, 1),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsController()),
            ChangeNotifierProvider.value(value: weightCtrl),
            ChangeNotifierProvider.value(value: bfCtrl),
            ChangeNotifierProvider(create: (_) => MealsController(persist: false)),
          ],
          child: MaterialApp(
            theme: AppTheme.light(const Color(0xFF7C3AED), 0),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: BodyCombinedStatsView(year: 2026),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('全年'));
      await tester.pumpAndSettle();

      expect(find.text('体重 × 体脂率双轴对比'), findsOneWidget);
      expect(find.text('70.0kg'), findsOneWidget);
      expect(find.text('20.0%'), findsOneWidget);
      expect(find.text('56.0kg'), findsOneWidget); // lean mass = 70 * 0.8
      expect(find.text('14.0kg'), findsOneWidget); // fat mass = 70 * 0.2
    });
  });
}
