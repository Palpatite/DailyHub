import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

class PickedTextFile {
  const PickedTextFile({
    required this.uri,
    required this.name,
    this.writePersisted = true,
  });

  final String uri;
  final String name;
  final bool writePersisted;
}

class SafFileService {
  static const _channel = MethodChannel('streak/saf_file');

  bool _isContentUri(String uri) => uri.startsWith('content://');

  Future<PickedTextFile?> pickMarkdownFile() async {
    if (Platform.isAndroid) {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('pickMarkdownFile');
      if (result == null) return null;
      final uri = result['uri'] as String?;
      if (uri == null || uri.isEmpty) return null;
      final name = (result['name'] as String?) ?? 'todo.md';
      final writePersisted = (result['writePersisted'] as bool?) ?? true;
      return PickedTextFile(
        uri: uri,
        name: name,
        writePersisted: writePersisted,
      );
    }

    final result = await FilePicker.platform.pickFiles(
      dialogTitle: '选择本地 Markdown 待办文件',
      type: FileType.custom,
      allowedExtensions: const ['md', 'markdown', 'txt'],
    );
    final file = result?.files.singleOrNull;
    final path = file?.path;
    if (path == null || path.isEmpty) return null;
    return PickedTextFile(uri: path, name: file!.name);
  }

  Future<PickedTextFile?> createMarkdownFile({
    String suggestedName = 'dailyhub_todos.md',
  }) async {
    if (Platform.isAndroid) {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'createMarkdownFile',
        {'name': suggestedName},
      );
      if (result == null) return null;
      final uri = result['uri'] as String?;
      if (uri == null || uri.isEmpty) return null;
      final name = (result['name'] as String?) ?? suggestedName;
      final writePersisted = (result['writePersisted'] as bool?) ?? true;
      return PickedTextFile(
        uri: uri,
        name: name,
        writePersisted: writePersisted,
      );
    }

    final path = await FilePicker.platform.saveFile(
      dialogTitle: '新建 Markdown 待办文件',
      fileName: suggestedName,
      type: FileType.custom,
      allowedExtensions: const ['md'],
    );
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    if (!file.existsSync()) {
      await file.writeAsString('# 待办清单\n\n', flush: true);
    }
    final name = path.split(RegExp(r'[\\/]')).last;
    return PickedTextFile(uri: path, name: name);
  }

  Future<String> readText(String uri) async {
    if (Platform.isAndroid && _isContentUri(uri)) {
      final text =
          await _channel.invokeMethod<String>('readText', {'uri': uri});
      return text ?? '';
    }
    final file = File(uri);
    if (!file.existsSync()) {
      throw FileSystemException('找不到绑定的 Markdown 文件', uri);
    }
    final bytes = await file.readAsBytes();
    return const Utf8Decoder(allowMalformed: true).convert(bytes);
  }

  Future<void> writeText(String uri, String content) async {
    if (Platform.isAndroid && _isContentUri(uri)) {
      await _channel.invokeMethod<void>(
        'writeText',
        {'uri': uri, 'content': content},
      );
      return;
    }
    final file = File(uri);
    await file.writeAsString(content, flush: true);
  }
}
