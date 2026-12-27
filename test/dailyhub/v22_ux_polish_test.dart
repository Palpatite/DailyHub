import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_date_picker.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/personal_info/data/personal_info_entry.dart';
import 'package:streak/features/personal_info/pages/personal_info_page.dart';
import 'package:streak/features/personal_info/state/personal_info_controller.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/todos/pages/todos_page.dart';
import 'package:streak/features/todos/state/markdown_todos_controller.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v22_ux_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await Hive.close().timeout(
      const Duration(seconds: 2),
      onTimeout: () => const <void>[],
    );
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } on FileSystemException {
      return;
    }
  });

  test('ItemCategory.medicine is renamed to 药食', () {
    expect(ItemCategory.medicine.label, '药食');
    expect(ItemCategory.medicine.shortLabel, '药食');
  });

  testWidgets('showAppDatePicker jumps Year -> Month grid -> Day calendar', (tester) async {
    DateTime? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                picked = await showAppDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 12, 26),
                  firstDate: DateTime(2020, 1, 1),
                  lastDate: DateTime(2030, 12, 31),
                );
              },
              child: const Text('Pick'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();

    // Tap Year header pill -> Year grid
    await tester.tap(find.text('2026年'));
    await tester.pumpAndSettle();
    expect(find.text('2028年'), findsOneWidget);

    // Pick 2028 -> must jump straight to 1-12 Month grid!
    await tester.tap(find.text('2028年'));
    await tester.pumpAndSettle();
    expect(find.text('5月'), findsOneWidget);
    expect(find.text('11月'), findsOneWidget);

    // Pick May -> Day grid -> pick 15 -> confirm
    await tester.tap(find.text('5月'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(picked, DateTime(2028, 5, 15));
  });

  testWidgets('AppSnackbar.success shows top overlay toast and auto-dismisses in 1.5s', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => AppSnackbar.success(context, '添加成功'),
              child: const Text('Toast'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Toast'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('添加成功'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    final pos = tester.getTopLeft(find.text('添加成功'));
    expect(pos.dy, lessThan(150));

    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.text('添加成功'), findsNothing);
  });

  testWidgets('TodosPage switches cleanly between 待办 and 物品 views', (tester) async {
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
        ],
        child: MaterialApp(
          theme: AppTheme.light(const Color(0xFF7C3AED), 0),
          home: const TodosPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default tab is 待办 -> Markdown section visible, 物品 section hidden
    expect(find.text('选择本地 .md 文件'), findsOneWidget);
    expect(find.text('添加物品'), findsNothing);

    // Switch to 物品 (no 全部 tab, no redundant 添加物品 button)
    await tester.tap(find.text('物品'));
    await tester.pumpAndSettle();
    expect(find.text('全部'), findsNothing);
    expect(find.text('添加物品'), findsNothing);
    expect(find.text('药食'), findsOneWidget);
    expect(find.text('电子产品'), findsOneWidget);
    expect(find.text('选择本地 .md 文件'), findsNothing);
  });

  testWidgets('PersonalInfoPage (档案) filters entries via top search bar', (tester) async {
    final ctrl = PersonalInfoController(
      persist: false,
      initialEntries: [
        PersonalInfoEntry(
          id: '1',
          group: PersonalInfoGroup.size,
          title: 'Nike 跑鞋',
          subTag: '鞋子',
          specs: const [InfoSpecField(label: 'EU', value: '42.5')],
          updatedAt: DateTime(2026, 12, 26),
        ),
        PersonalInfoEntry(
          id: '2',
          group: PersonalInfoGroup.address,
          title: '公司',
          recipient: '张三',
          detail: '浦东新区',
          updatedAt: DateTime(2026, 12, 25),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsController()),
          ChangeNotifierProvider.value(value: ctrl),
        ],
        child: MaterialApp(
          theme: AppTheme.light(const Color(0xFF7C3AED), 0),
          home: const PersonalInfoPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('档案'), findsOneWidget);
    // Default group is 快递地址 (公司 visible, Nike 跑鞋 in 尺码档案)
    expect(find.text('公司'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '42.5');
    await tester.pumpAndSettle();

    expect(find.text('Nike 跑鞋'), findsOneWidget);
    expect(find.text('公司'), findsNothing);
  });

  testWidgets('AppSnackbar cleans up timer when host overlay disposes mid-toast', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => AppSnackbar.success(context, '瞬时提示'),
              child: const Text('Go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('瞬时提示'), findsOneWidget);
    // Replace tree immediately before 1.5s timer fires — must not leave pending timer or throw!
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('showAppDatePicker renders 6-row month (2026-08) without clipping day 31', (tester) async {
    DateTime? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                picked = await showAppDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 8, 1),
                  firstDate: DateTime(2020, 1, 1),
                  lastDate: DateTime(2030, 12, 31),
                );
              },
              child: const Text('Pick6'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('31'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(picked, DateTime(2026, 8, 31));
    expect(tester.takeException(), isNull);
  });
}
