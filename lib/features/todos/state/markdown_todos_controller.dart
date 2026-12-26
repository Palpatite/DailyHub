import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/services/saf_file_service.dart';
import 'package:streak/services/todos_widget_service.dart';

class MarkdownTodosController extends ChangeNotifier {
  MarkdownTodosController({
    SafFileService? storage,
    bool persistHandle = true,
  })  : _storage = storage ?? SafFileService(),
        _persistHandle = persistHandle {
    if (_persistHandle) {
      _uri = LocalStore.setting(_uriKey, '');
      _fileName = LocalStore.setting(_nameKey, '');
      if (_uri.isNotEmpty) {
        unawaited(reload());
      }
    }
  }

  static const _uriKey = 'mdTodoUri';
  static const _nameKey = 'mdTodoName';

  final SafFileService _storage;
  final bool _persistHandle;

  String _uri = '';
  String _fileName = '';
  String _rawContent = '';
  List<MarkdownTodoItem> _items = const [];
  bool _loading = false;
  bool _binding = false;
  String? _error;
  String? _writePermissionWarning;
  Future<void> _writeChain = Future<void>.value();

  bool get isBound => _uri.isNotEmpty;
  String get uri => _uri;
  String get fileName => _fileName;
  List<MarkdownTodoItem> get items => _items;
  bool get loading => _loading;
  String? get error => _error;
  String? get writePermissionWarning => _writePermissionWarning;

  void clearWritePermissionWarning() {
    if (_writePermissionWarning == null) return;
    _writePermissionWarning = null;
    notifyListeners();
  }

  void _syncWidget() {
    if (!_persistHandle) return;
    unawaited(
      TodosWidgetService.syncMarkdown(
        uri: _uri,
        fileName: _fileName,
        items: _items,
      ),
    );
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeChain = _writeChain.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  Future<bool> bindFile({bool createNew = false}) async {
    _binding = true;
    try {
      final picked = createNew
          ? await _storage.createMarkdownFile()
          : await _storage.pickMarkdownFile();
      if (picked == null) return false;
      final content = await _storage.readText(picked.uri);
      _uri = picked.uri;
      _fileName = picked.name;
      _rawContent = content;
      _items = MarkdownTodoParser.parse(content);
      _error = null;
      _writePermissionWarning = picked.writePersisted
          ? null
          : '当前文件提供方未授予永久写入权限，应用重启或桌面小组件直勾后可能需要重新绑定（建议优先选择手机本地存储中的 .md 文件）。';
      if (_persistHandle) {
        await LocalStore.writeSetting(_uriKey, _uri);
        await LocalStore.writeSetting(_nameKey, _fileName);
      }
      _syncWidget();
      notifyListeners();
      return true;
    } catch (e) {
      _error = '绑定文件失败：$e';
      notifyListeners();
      return false;
    } finally {
      _binding = false;
    }
  }

  Future<bool> bindDirectPath(String path) async {
    _binding = true;
    try {
      final content = await _storage.readText(path);
      _uri = path;
      _fileName = path.split(RegExp(r'[\\/]')).last;
      _rawContent = content;
      _items = MarkdownTodoParser.parse(content);
      _error = null;
      _writePermissionWarning = null;
      if (_persistHandle) {
        await LocalStore.writeSetting(_uriKey, _uri);
        await LocalStore.writeSetting(_nameKey, _fileName);
      }
      _syncWidget();
      notifyListeners();
      return true;
    } catch (e) {
      _error = '读取待办文件失败：$e';
      notifyListeners();
      return false;
    } finally {
      _binding = false;
    }
  }

  Future<void> unbind() async {
    _uri = '';
    _fileName = '';
    _rawContent = '';
    _items = const [];
    _error = null;
    _writePermissionWarning = null;
    if (_persistHandle) {
      await LocalStore.writeSetting(_uriKey, '');
      await LocalStore.writeSetting(_nameKey, '');
    }
    _syncWidget();
    notifyListeners();
  }

  Future<void> reload() async {
    if (!isBound || _binding) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _rawContent = await _storage.readText(_uri);
      _items = MarkdownTodoParser.parse(_rawContent);
      _syncWidget();
    } catch (e) {
      _error = '读取待办文件失败，请重新绑定：$e';
      _items = const [];
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> add(String text) => _serialized(() async {
        if (!isBound || text.trim().isEmpty) return false;
        try {
          final current = await _storage.readText(_uri);
          final updated = MarkdownTodoParser.appendTodo(current, text);
          await _storage.writeText(_uri, updated);
          _rawContent = updated;
          _items = MarkdownTodoParser.parse(updated);
          _error = null;
          _syncWidget();
          notifyListeners();
          return true;
        } catch (e) {
          _error = '写入待办失败：$e';
          notifyListeners();
          return false;
        }
      });

  Future<bool> toggle(MarkdownTodoItem item) => _serialized(() async {
        if (!isBound) return false;
        try {
          final current = await _storage.readText(_uri);
          final idx = MarkdownTodoParser.findMatchingLineIndex(current, item);
          if (idx == null) {
            _rawContent = current;
            _items = MarkdownTodoParser.parse(current);
            _error = '原文件已被外部修改，已自动刷新列表';
            notifyListeners();
            return false;
          }
          final updated = MarkdownTodoParser.toggleLine(current, idx);
          await _storage.writeText(_uri, updated);
          _rawContent = updated;
          _items = MarkdownTodoParser.parse(updated);
          _error = null;
          _syncWidget();
          notifyListeners();
          return true;
        } catch (e) {
          _error = '更新待办状态失败：$e';
          notifyListeners();
          return false;
        }
      });

  Future<bool> edit(MarkdownTodoItem item, String newText) =>
      _serialized(() async {
        final cleaned = newText.trim();
        if (!isBound || cleaned.isEmpty) return false;
        try {
          final current = await _storage.readText(_uri);
          final idx = MarkdownTodoParser.findMatchingLineIndex(current, item);
          if (idx == null) {
            _rawContent = current;
            _items = MarkdownTodoParser.parse(current);
            _error = '原文件已被外部修改，已自动刷新列表';
            notifyListeners();
            return false;
          }
          final updated = MarkdownTodoParser.editLine(current, idx, cleaned);
          await _storage.writeText(_uri, updated);
          _rawContent = updated;
          _items = MarkdownTodoParser.parse(updated);
          _error = null;
          _syncWidget();
          notifyListeners();
          return true;
        } catch (e) {
          _error = '修改待办失败：$e';
          notifyListeners();
          return false;
        }
      });

  Future<bool> delete(MarkdownTodoItem item) => _serialized(() async {
        if (!isBound) return false;
        try {
          final current = await _storage.readText(_uri);
          final idx = MarkdownTodoParser.findMatchingLineIndex(current, item);
          if (idx == null) {
            _rawContent = current;
            _items = MarkdownTodoParser.parse(current);
            _error = '原文件已被外部修改，已自动刷新列表';
            notifyListeners();
            return false;
          }
          final updated = MarkdownTodoParser.deleteLine(current, idx);
          await _storage.writeText(_uri, updated);
          _rawContent = updated;
          _items = MarkdownTodoParser.parse(updated);
          _error = null;
          _syncWidget();
          notifyListeners();
          return true;
        } catch (e) {
          _error = '删除待办失败：$e';
          notifyListeners();
          return false;
        }
      });
}
