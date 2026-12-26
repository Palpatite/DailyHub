import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/features/todos/state/markdown_todos_controller.dart';
import 'package:streak/services/daily_widget_service.dart';
import 'package:streak/services/saf_file_service.dart';
import 'package:streak/services/todos_widget_service.dart';

class _FakeSafStorage extends SafFileService {
  _FakeSafStorage({required this.writePersisted});

  final bool writePersisted;

  @override
  Future<PickedTextFile?> pickMarkdownFile() async => PickedTextFile(
        uri: 'content://mock/todos.md',
        name: 'todos.md',
        writePersisted: writePersisted,
      );

  @override
  Future<String> readText(String uri) async => '- [ ] 买牛奶\n- [x] 取快递\n';

  @override
  Future<void> writeText(String uri, String content) async {}
}

void main() {
  group('TodosWidgetService.encodeMarkdown', () {
    test('encodes markdown uri, lineIndex, todos and urgentSummary', () {
      const md = '# 今日\n- [ ] 买牛奶\n- [x] 取快递\n- [ ] 回复邮件\n';
      final items = MarkdownTodoParser.parse(md);
      final encoded = TodosWidgetService.encodeMarkdown(
        uri: 'content://com.android.externalstorage/todos.md',
        fileName: 'todos.md',
        items: items,
        urgentSummary: '1 项过期 · 2 项临期',
      );

      final decoded = jsonDecode(encoded) as Map<String, dynamic>;
      expect(decoded['mode'], 'markdown');
      expect(decoded['mdUri'], 'content://com.android.externalstorage/todos.md');
      expect(decoded['fileName'], 'todos.md');
      expect(decoded['urgentSummary'], '1 项过期 · 2 项临期');

      final todos = (decoded['todos'] as List).cast<Map<String, dynamic>>();
      expect(todos.length, 3);
      // Pending items come first, done items after
      expect(todos[0]['title'], '买牛奶');
      expect(todos[0]['lineIndex'], 1);
      expect(todos[0]['done'], isNot(true));
      expect(todos[0]['id'], 'md:1');
      expect(todos[1]['title'], '回复邮件');
      expect(todos[1]['lineIndex'], 3);
      expect(todos[2]['title'], '取快递');
      expect(todos[2]['done'], true);
      expect(todos[2]['lineIndex'], 2);
    });
  });

  group('DailyWidgetService payloads', () {
    final now = DateTime(2026, 12, 26, 12, 0);

    test('encodeOverview captures latest weight, delta, calories, goal, and top urgent items', () {
      final weights = [
        WeightEntry(
          id: 'w2',
          recordedAt: DateTime(2026, 12, 26, 8, 0),
          weightKg: 67.5,
          updatedAt: now,
        ),
        WeightEntry(
          id: 'w1',
          recordedAt: DateTime(2026, 12, 24, 8, 0),
          weightKg: 68.2,
          updatedAt: now,
        ),
      ];
      final meals = [
        MealEntry(
          id: 'm1',
          eatenAt: DateTime(2026, 12, 26, 8, 30),
          mealType: MealType.breakfast,
          description: '燕麦牛奶',
          calories: 420,
          updatedAt: now,
        ),
        MealEntry(
          id: 'm2',
          eatenAt: DateTime(2026, 12, 26, 12, 15),
          mealType: MealType.lunch,
          description: '鸡胸肉沙拉',
          calories: 580,
          updatedAt: now,
        ),
        MealEntry(
          id: 'm-yesterday',
          eatenAt: DateTime(2026, 12, 25, 19, 0),
          mealType: MealType.dinner,
          description: '昨日晚餐',
          calories: 900,
          updatedAt: now,
        ),
      ];
      final items = [
        TrackedItem(
          id: 'i1',
          category: ItemCategory.medicine,
          name: '布洛芬',
          expiryDate: DateTime(2026, 12, 20),
          remindDaysBefore: 30,
          updatedAt: now,
        ),
        TrackedItem(
          id: 'i2',
          category: ItemCategory.electronics,
          name: 'MacBook',
          expiryDate: DateTime(2027, 1, 5),
          remindDaysBefore: 30,
          updatedAt: now,
        ),
      ];

      final raw = DailyWidgetService.encodeOverview(
        weights: weights,
        meals: meals,
        dailyCalorieGoal: 2000,
        items: items,
        now: now,
      );
      final data = jsonDecode(raw) as Map<String, dynamic>;
      expect(data['weightKg'], 67.5);
      expect((data['weightDelta'] as num).toDouble(), closeTo(-0.7, 0.001));
      expect(data['todayCalories'], 1000);
      expect(data['calorieGoal'], 2000);
      expect(data['mealCount'], 2);

      final urgent = (data['urgentItems'] as List).cast<Map<String, dynamic>>();
      expect(urgent.length, 2);
      expect(urgent.first['name'], '布洛芬');
      expect(urgent.first['urgency'], 'expired');
      expect(urgent[1]['name'], 'MacBook');
      expect(urgent[1]['urgency'], 'warning');
    });

    test('encodeItemExpiry sorts by urgency and computes summary counts', () {
      final items = [
        TrackedItem(
          id: 'safe',
          category: ItemCategory.electronics,
          name: '显示器',
          expiryDate: DateTime(2028, 1, 1),
          remindDaysBefore: 30,
          updatedAt: now,
        ),
        TrackedItem(
          id: 'exp',
          category: ItemCategory.medicine,
          name: '眼药水',
          expiryDate: DateTime(2026, 12, 24),
          remindDaysBefore: 30,
          updatedAt: now,
        ),
        TrackedItem(
          id: 'warn',
          category: ItemCategory.medicine,
          name: '维C',
          expiryDate: DateTime(2027, 1, 10),
          remindDaysBefore: 30,
          updatedAt: now,
        ),
      ];

      final raw = DailyWidgetService.encodeItemExpiry(items: items, now: now);
      final data = jsonDecode(raw) as Map<String, dynamic>;
      expect(data['expiredCount'], 1);
      expect(data['warningCount'], 1);
      expect(data['totalCount'], 3);
      final list = (data['items'] as List).cast<Map<String, dynamic>>();
      expect(list.map((e) => e['name']), ['眼药水', '维C', '显示器']);
    });
  });

  group('SAF writePersisted warning', () {
    test('sets friendly warning when SAF did not persist write permission', () async {
      final ctrl = MarkdownTodosController(
        storage: _FakeSafStorage(writePersisted: false),
        persistHandle: false,
      );
      final ok = await ctrl.bindFile();
      expect(ok, true);
      expect(ctrl.writePermissionWarning, isNotNull);
      expect(ctrl.writePermissionWarning, contains('权限'));
    });

    test('has no warning when SAF persisted write permission', () async {
      final ctrl = MarkdownTodosController(
        storage: _FakeSafStorage(writePersisted: true),
        persistHandle: false,
      );
      final ok = await ctrl.bindFile();
      expect(ok, true);
      expect(ctrl.writePermissionWarning, isNull);
    });
  });
}
