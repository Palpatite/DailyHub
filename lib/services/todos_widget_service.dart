import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/core/utils/app_dirs.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/features/todos/data/todo.dart';
import 'package:streak/features/todos/data/todo_groups.dart';
import 'package:streak/services/daily_widget_service.dart';
import 'package:streak/services/home_widget_service.dart';

class TodosWidgetService {
  const TodosWidgetService._();

  static const _provider = 'TodosWidgetProvider';

  static const _maxTodos = 40;

  static const _maxDone = 10;

  static Timer? _pendingSync;

  static void syncSoon(List<Todo> todos) {
    _pendingSync?.cancel();
    _pendingSync = Timer(const Duration(milliseconds: 700), () {
      _pendingSync = null;
      sync(todos);
    });
  }

  static Future<void> sync(List<Todo> todos) async {
    _pendingSync?.cancel();
    _pendingSync = null;
    if (!hasHomeWidgets) return;
    // Do not overwrite bound Markdown todos widget with legacy internal todos.
    try {
      if (LocalStore.setting('mdTodoUri', '').isNotEmpty) return;
    } catch (_) {}
    try {
      await HomeWidgetService.prepare();
      await HomeWidget.saveWidgetData<String>('todos_data', _encode(todos));
      await HomeWidget.updateWidget(androidName: _provider, iOSName: _provider);
    } catch (e) {
      debugPrint('To-do widget sync failed: $e');
    }
  }

  static Future<void> syncMarkdown({
    required String uri,
    required String fileName,
    required List<MarkdownTodoItem> items,
    String? urgentSummary,
  }) async {
    _pendingSync?.cancel();
    _pendingSync = null;
    if (!hasHomeWidgets) return;
    try {
      await HomeWidgetService.prepare();
      var summary = urgentSummary;
      if (summary == null) {
        try {
          summary = DailyWidgetService.urgentSummaryOf(LocalStore.readItems());
        } catch (_) {
          summary = '';
        }
      }
      await HomeWidget.saveWidgetData<String>(
        'todos_data',
        encodeMarkdown(
          uri: uri,
          fileName: fileName,
          items: items,
          urgentSummary: summary,
        ),
      );
      await HomeWidget.updateWidget(androidName: _provider, iOSName: _provider);
    } catch (e) {
      debugPrint('Markdown to-do widget sync failed: $e');
    }
  }

  static String encodeMarkdown({
    required String uri,
    required String fileName,
    required List<MarkdownTodoItem> items,
    String urgentSummary = '',
  }) {
    final today = AppClock.today();
    final pending = items.where((i) => !i.done).take(_maxTodos);
    final done = items.where((i) => i.done).take(_maxDone);
    final listed = [...pending, ...done];

    return json.encode({
      'mode': 'markdown',
      'mdUri': uri,
      'fileName': fileName,
      'urgentSummary': urgentSummary,
      'epochDay': today.epochDay,
      'todos': [
        for (final item in listed)
          {
            'id': 'md:${item.lineIndex}',
            'lineIndex': item.lineIndex,
            'title': item.text,
            'day': -1,
            'priority': 0,
            if (item.done) 'done': true,
          },
      ],
    });
  }

  /// Refreshes only the `urgentSummary` banner inside an existing Markdown todos widget payload.
  static Future<void> refreshUrgentSummary() async {
    if (!hasHomeWidgets) return;
    try {
      await HomeWidgetService.prepare();
      final raw = await HomeWidget.getWidgetData<String>('todos_data');
      if (raw == null || raw.isEmpty) return;
      final decoded = json.decode(raw);
      if (decoded is! Map || decoded['mode'] != 'markdown') return;
      final map = Map<String, dynamic>.from(decoded);
      map['urgentSummary'] =
          DailyWidgetService.urgentSummaryOf(LocalStore.readItems());
      await HomeWidget.saveWidgetData<String>('todos_data', json.encode(map));
      await HomeWidget.updateWidget(androidName: _provider, iOSName: _provider);
    } catch (e) {
      debugPrint('Urgent summary widget refresh failed: $e');
    }
  }

  static String _encode(List<Todo> todos) {
    final today = AppClock.today();
    final listed = [
      for (final section in groupPending(
        todos,
        today,
        lowFirst: LocalStore.setting('todoLowFirst', false),
        sort: todoSortOf(LocalStore.setting('todoSortBy', 0)),
      ))
        ...section.todos,
    ].take(_maxTodos).toList()
      ..addAll(
        sortCompleted(todos)
            .where((todo) => todo.doneAt?.atMidnight == today)
            .take(_maxDone),
      );

    return json.encode({
      'epochDay': today.epochDay,
      'todos': [
        for (final todo in listed)
          {
            'id': todo.id,
            'title': todo.title,
            'day': todo.due?.epochDay ?? -1,
            'priority': todo.priority.index,
            if (todo.done) 'done': true,
            if (todo.minutes != null) 'minutes': todo.minutes,
          },
      ],
    });
  }
}
