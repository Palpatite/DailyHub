import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/features/todos/state/markdown_todos_controller.dart';
import 'package:streak/services/saf_file_service.dart';

void main() {
  group('MarkdownTodoParser', () {
    test('parses tasks and preserves headings, blank lines, and CRLF', () {
      const source = '# 我的待办\r\n\r\n- [ ] 买护手霜\r\n- [x] 整理书桌\r\n普通备注行\r\n';
      final items = MarkdownTodoParser.parse(source);
      expect(items.length, 2);
      expect(items[0].text, '买护手霜');
      expect(items[0].done, isFalse);
      expect(items[1].text, '整理书桌');
      expect(items[1].done, isTrue);

      final toggled = MarkdownTodoParser.toggleLine(source, items[0].lineIndex);
      expect(toggled, '# 我的待办\r\n\r\n- [x] 买护手霜\r\n- [x] 整理书桌\r\n普通备注行\r\n');

      final appended = MarkdownTodoParser.appendTodo(toggled, '预约体检');
      expect(appended, '# 我的待办\r\n\r\n- [x] 买护手霜\r\n- [x] 整理书桌\r\n普通备注行\r\n- [ ] 预约体检\r\n');

      final deleted = MarkdownTodoParser.deleteLine(appended, items[1].lineIndex);
      expect(deleted, '# 我的待办\r\n\r\n- [x] 买护手霜\r\n普通备注行\r\n- [ ] 预约体检\r\n');
    });

    test('handles empty file and uppercase [X]', () {
      final appended = MarkdownTodoParser.appendTodo('', '第一条任务');
      expect(appended, '- [ ] 第一条任务\n');

      final parsed = MarkdownTodoParser.parse('  * [X] 完成项');
      expect(parsed.single.done, isTrue);
      expect(parsed.single.text, '完成项');

      final unchecked = MarkdownTodoParser.toggleLine('  * [X] 完成项', 0);
      expect(unchecked, '  * [ ] 完成项');
    });
  });

  group('MarkdownTodosController two-way file sync', () {
    late Directory tempDir;
    late File mdFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('dailyhub_md_todo_');
      mdFile = File('${tempDir.path}/todo.md');
      await mdFile.writeAsString('# Daily\n- [ ] 喝水\n- [x] 跑步\n');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('reads, adds, toggles, deletes, and reloads external edits', () async {
      final controller = MarkdownTodosController(
        storage: SafFileService(),
        persistHandle: false,
      );

      await controller.bindDirectPath(mdFile.path);
      expect(controller.isBound, isTrue);
      expect(controller.fileName, 'todo.md');
      expect(controller.items.length, 2);

      await controller.add('买电池');
      expect(controller.items.length, 3);
      expect(await mdFile.readAsString(), contains('- [ ] 买电池'));

      await controller.toggle(controller.items.first);
      expect(controller.items.first.done, isTrue);
      expect(await mdFile.readAsString(), contains('- [x] 喝水'));

      await controller.delete(controller.items[1]);
      expect(controller.items.length, 2);
      expect(await mdFile.readAsString(), isNot(contains('跑步')));
      expect(await mdFile.readAsString(), startsWith('# Daily\n'));

      // Simulate external Obsidian edit
      await mdFile.writeAsString('# Daily\n- [ ] 外部新增任务\n');
      await controller.reload();
      expect(controller.items.single.text, '外部新增任务');
    });
  });
}
