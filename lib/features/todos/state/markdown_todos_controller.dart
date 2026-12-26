import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/services/saf_file_service.dart';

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
  String? _error;

  bool get isBound => _uri.isNotEmpty;
  String get uri => _uri;
  String get fileName => _fileName;
  List<MarkdownTodoItem> get items => _items;
  bool get loading => _loading;
  String? get error => _error;

  Future<bool> bindFile({bool createNew = false}) async {
    try {
      final picked = createNew
          ? await _storage.createMarkdownFile()
          : await _storage.pickMarkdownFile();
      if (picked == null) return false;
      _uri = picked.uri;
      _fileName = picked.name;
      if (_persistHandle) {
        await LocalStore.writeSetting(_uriKey, _uri);
        await LocalStore.writeSetting(_nameKey, _fileName);
      }
      await reload();
      return true;
    } catch (e) {
      _error = '绑定文件失败：$e';
      notifyListeners();
      return false;
    }
  }

  Future<void> bindDirectPath(String path) async {
    _uri = path;
    _fileName = path.split(RegExp(r'[\\/]')).last;
    if (_persistHandle) {
      await LocalStore.writeSetting(_uriKey, _uri);
      await LocalStore.writeSetting(_nameKey, _fileName);
    }
    await reload();
  }

  Future<void> unbind() async {
    _uri = '';
    _fileName = '';
    _rawContent = '';
    _items = const [];
    _error = null;
    if (_persistHandle) {
      await LocalStore.writeSetting(_uriKey, '');
      await LocalStore.writeSetting(_nameKey, '');
    }
    notifyListeners();
  }

  Future<void> reload() async {
    if (!isBound) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _rawContent = await _storage.readText(_uri);
      _items = MarkdownTodoParser.parse(_rawContent);
    } catch (e) {
      _error = '读取待办文件失败，请重新绑定：$e';
      _items = const [];
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> add(String text) async {
    if (!isBound || text.trim().isEmpty) return;
    try {
      // Read latest content first to minimize clobbering external edits.
      final current = await _storage.readText(_uri);
      final updated = MarkdownTodoParser.appendTodo(current, text);
      await _storage.writeText(_uri, updated);
      _rawContent = updated;
      _items = MarkdownTodoParser.parse(updated);
      _error = null;
      notifyListeners();
    } catch (e) {
      _error = '写入待办失败：$e';
      notifyListeners();
    }
  }

  Future<void> toggle(MarkdownTodoItem item) async {
    if (!isBound) return;
    try {
      final updated = MarkdownTodoParser.toggleLine(_rawContent, item.lineIndex);
      await _storage.writeText(_uri, updated);
      _rawContent = updated;
      _items = MarkdownTodoParser.parse(updated);
      _error = null;
      notifyListeners();
    } catch (e) {
      _error = '更新待办状态失败：$e';
      notifyListeners();
    }
  }

  Future<void> delete(MarkdownTodoItem item) async {
    if (!isBound) return;
    try {
      final updated = MarkdownTodoParser.deleteLine(_rawContent, item.lineIndex);
      await _storage.writeText(_uri, updated);
      _rawContent = updated;
      _items = MarkdownTodoParser.parse(updated);
      _error = null;
      notifyListeners();
    } catch (e) {
      _error = '删除待办失败：$e';
      notifyListeners();
    }
  }
}
