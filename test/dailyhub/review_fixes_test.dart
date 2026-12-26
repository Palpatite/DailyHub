import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/data_location.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/features/todos/pages/todos_page.dart';
import 'package:streak/features/todos/state/markdown_todos_controller.dart';
import 'package:streak/services/image_cleanup_service.dart';
import 'package:streak/services/notification_service.dart';
import 'package:streak/services/saf_file_service.dart';

class _FailingWriteSafService extends SafFileService {
  _FailingWriteSafService(this._content);

  final String _content;

  @override
  Future<String> readText(String uri) async => _content;

  @override
  Future<void> writeText(String uri, String content) async {
    throw const FileSystemException('Simulated write failure');
  }
}

class _MemorySafService extends SafFileService {
  _MemorySafService(this.content);

  String content;

  @override
  Future<String> readText(String uri) async => content;

  @override
  Future<void> writeText(String uri, String newContent) async {
    content = newContent;
  }
}

void main() {
  test('C1 & C4: item notification ID is >= 1500000000 and Windows GUID is unique', () {
    final id = NotificationService.itemNotificationId('med-123');
    expect(id, greaterThanOrEqualTo(1500000000));
    expect(id, lessThan(1600000000));
    expect(
      NotificationService.windowsToastGuid,
      isNot('cfb32a7d-9c06-495b-8afa-df8829d33edc'),
    );
  });

  test('C2: DataLocation includes weights, meals, items boxes and meals folder', () {
    expect(DataLocation.boxes, containsAll(['weights', 'meals', 'items']));
    expect(DataLocation.folders, contains('meals'));
  });

  test('I1: NotificationService.openFromPayload routes item: payload away from habits', () {
    String? openedHabit;
    var openedTodos = 0;
    final prevHabit = NotificationService.onOpenHabit;
    final prevTodos = NotificationService.onOpenTodos;
    addTearDown(() {
      NotificationService.onOpenHabit = prevHabit;
      NotificationService.onOpenTodos = prevTodos;
    });
    NotificationService.onOpenHabit = (id) => openedHabit = id;
    NotificationService.onOpenTodos = ([_]) => openedTodos++;

    NotificationService.openFromPayload('item:med-42');
    expect(openedHabit, isNull);
    expect(openedTodos, 1);
  });

  test('I9: MarkdownTodoParser skips fenced code blocks and preserves mixed EOL', () {
    const source = '# Header\r\n```md\n- [ ] code example\n```\n- [ ] real task\n';
    final items = MarkdownTodoParser.parse(source);
    expect(items.length, 1);
    expect(items.single.text, 'real task');

    final toggled = MarkdownTodoParser.toggleLine(source, items.single.lineIndex);
    expect(toggled, '# Header\r\n```md\n- [ ] code example\n```\n- [x] real task\n');
  });

  test('C5 & I4: toggle/delete preserve external edits and add returns false on write error', () async {
    final dir = await Directory.systemTemp.createTemp('dailyhub_c5_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final file = File('${dir.path}/todo.md');
    await file.writeAsString('- [ ] A\n- [ ] B\n');

    final ctrl = MarkdownTodosController(persistHandle: false);
    await ctrl.bindDirectPath(file.path);
    final itemB = ctrl.items[1];

    // External Obsidian edit inserts a heading & line above B, shifting B's line index!
    await file.writeAsString('# Inserted Externally\n- [ ] External\n- [ ] A\n- [ ] B\n');

    await ctrl.toggle(itemB);
    final afterToggle = await file.readAsString();
    expect(afterToggle, contains('# Inserted Externally'));
    expect(afterToggle, contains('- [ ] External'));
    expect(afterToggle, contains('- [x] B'));

    // Failing write returns false
    final failing = MarkdownTodosController(
      storage: _FailingWriteSafService('- [ ] X\n'),
      persistHandle: false,
    );
    await failing.bindDirectPath('fake.md');
    final ok = await failing.add('New task');
    expect(ok, isFalse);
  });

  test('I6: ImageCleanupService.inUse retains meal photos', () async {
    final dir = await Directory.systemTemp.createTemp('dailyhub_img_');
    await LocalStore.initForTest(dir.path);
    addTearDown(() async {
      await Hive.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final meals = MealsController();
    await meals.addMeal(
      mealType: MealType.lunch,
      description: 'Salad',
      photoPath: '${dir.path}/meals/lunch.jpg',
    );
    expect(ImageCleanupService.inUse(), contains('${dir.path}/meals/lunch.jpg'));
  });

  testWidgets('C6: showQuickMarkdownTodoSheet disposes controller safely on close',
      (tester) async {
    final dir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('dailyhub_c6_'),
    );
    await tester.runAsync(() => LocalStore.initForTest(dir!.path));
    addTearDown(() async {
      await tester.runAsync(() async {
        await Hive.close().timeout(
          const Duration(seconds: 2),
          onTimeout: () => const <void>[],
        );
        try {
          if (dir!.existsSync()) dir.deleteSync(recursive: true);
        } on FileSystemException {
          return;
        }
      });
    });

    final mem = _MemorySafService('- [ ] Existing\n');
    final todos = MarkdownTodosController(storage: mem, persistHandle: false);
    await todos.bindDirectPath('todo.md');

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider<MarkdownTodosController>.value(value: todos),
      ],
      child: MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showQuickMarkdownTodoSheet(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Buy milk');
    await tester.tap(find.text('添加到 Markdown'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(todos.items.any((i) => i.text == 'Buy milk'), isTrue);
  });
}
