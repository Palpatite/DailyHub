import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/personal_info/data/personal_info_entry.dart';
import 'package:streak/features/personal_info/pages/personal_info_page.dart';
import 'package:streak/features/personal_info/state/personal_info_controller.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/features/todos/pages/todos_page.dart';
import 'package:streak/features/todos/state/markdown_todos_controller.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v23_');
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

  test('MarkdownTodoParser.editLine preserves prefix, checkbox state, and CRLF', () {
    const raw = '# 清单\r\n  - [x] 旧内容\r\n- [ ] 第二条\r\n';
    final updated = MarkdownTodoParser.editLine(raw, 1, '修改后的内容');
    expect(updated, '# 清单\r\n  - [x] 修改后的内容\r\n- [ ] 第二条\r\n');
  });

  test('TrackedItem persists custom tag in toMap/fromMap', () {
    final item = TrackedItem(
      id: 't1',
      category: ItemCategory.subscription,
      name: 'ChatGPT Plus',
      expiryDate: DateTime(2027, 1, 1),
      tag: 'AI工具',
      updatedAt: DateTime(2026, 12, 27),
    );
    final restored = TrackedItem.fromMap(item.toMap());
    expect(restored.tag, 'AI工具');
  });

  testWidgets('PersonalInfoPage omits 全部, groups by custom tag collapsible, and searches globally across groups', (tester) async {
    final ctrl = PersonalInfoController(
      persist: false,
      initialEntries: [
        PersonalInfoEntry(
          id: '1',
          group: PersonalInfoGroup.address,
          title: '家里',
          subTag: '本人',
          recipient: '杨治宇',
          phone: '13800138000',
          detail: '上海市浦东新区',
          updatedAt: DateTime(2026, 12, 27),
        ),
        PersonalInfoEntry(
          id: '2',
          group: PersonalInfoGroup.size,
          title: 'Nike 跑鞋',
          subTag: '运动鞋',
          specs: const [InfoSpecField(label: 'EU', value: '42.5')],
          updatedAt: DateTime(2026, 12, 26),
        ),
        PersonalInfoEntry(
          id: '3',
          group: PersonalInfoGroup.custom,
          title: '开票信息',
          subTag: '',
          specs: const [
            InfoSpecField(label: '税号', value: '91310000123456'),
            InfoSpecField(label: '开户行', value: '招商银行'),
          ],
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

    // 「全部」 tab must NOT exist
    expect(find.text('全部'), findsNothing);
    // Default group is 快递地址, grouped under 本人
    expect(find.text('本人'), findsOneWidget);
    expect(find.text('家里'), findsOneWidget);
    expect(find.text('Nike 跑鞋'), findsNothing);

    // Collapsing 本人 hides 家里
    await tester.tap(find.text('本人'));
    await tester.pumpAndSettle();
    expect(find.text('家里'), findsNothing);

    // Switch to 常用信息 -> ungrouped entry appears under 未分组 with per-field copy icons
    await tester.tap(find.text('常用信息'));
    await tester.pumpAndSettle();
    expect(find.text('未分组'), findsOneWidget);
    expect(find.text('91310000123456'), findsOneWidget);
    expect(find.text('招商银行'), findsOneWidget);

    // Global multi-keyword search finds Nike 跑鞋 even while on 常用信息 tab,
    // and finds 家里 even though 本人 was collapsed earlier!
    await tester.tap(find.byIcon(LucideIcons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '运动鞋 42.5');
    await tester.pumpAndSettle();
    expect(find.text('Nike 跑鞋'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '浦东');
    await tester.pumpAndSettle();
    expect(find.text('家里'), findsOneWidget);
  });

  testWidgets('TodosPage groups items by custom tag with collapsible header and 未分组', (tester) async {
    final itemsCtrl = ItemsController(
      persist: false,
      onSchedule: (_) async {},
      onCancel: (_) async {},
      initialItems: [
        TrackedItem(
          id: 'i1',
          category: ItemCategory.subscription,
          name: '超长名称的云端订阅服务年度尊享版',
          expiryDate: DateTime(2027, 2, 1),
          tag: '效率软件',
          updatedAt: DateTime(2026, 12, 27),
        ),
        TrackedItem(
          id: 'i2',
          category: ItemCategory.medicine,
          name: '维生素D3',
          expiryDate: DateTime(2027, 3, 1),
          tag: '',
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
          ChangeNotifierProvider.value(value: itemsCtrl),
        ],
        child: MaterialApp(
          theme: AppTheme.light(const Color(0xFF7C3AED), 0),
          home: const TodosPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('物品 (2)'));
    await tester.pumpAndSettle();
    // Default category is 药食 (no 全部 tab) -> 维生素D3 under 未分组
    expect(find.text('全部'), findsNothing);
    expect(find.text('未分组'), findsOneWidget);
    expect(find.text('维生素D3'), findsOneWidget);

    // Switch to 订阅服务 -> 超长名称的云端订阅服务年度尊享版 under 效率软件
    await tester.tap(find.text('订阅服务'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('效率软件'), findsOneWidget);
    expect(find.text('超长名称的云端订阅服务年度尊享版'), findsOneWidget);

    // Collapse 效率软件 group
    await tester.tap(find.text('效率软件'));
    await tester.pumpAndSettle();
    expect(find.text('超长名称的云端订阅服务年度尊享版'), findsNothing);
  });
}
