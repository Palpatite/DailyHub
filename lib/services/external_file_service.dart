import 'dart:async';
import 'dart:io';

import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:flutter/services.dart';

class ExternalFileService {
  ExternalFileService();

  static const _channel = MethodChannel('daily_hub/open_file');

  final _controller = StreamController<OpenedDocument>.broadcast();
  Stream<OpenedDocument> get onDocumentOpened => _controller.stream;

  static OpenedDocument? fromArgs(List<String> args) {
    for (final raw in args) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty || trimmed.startsWith('-')) continue;
      final kind = detectDocumentKind(trimmed);
      if (kind == null) continue;
      final file = File(trimmed);
      if (!file.existsSync()) continue;
      final segments = trimmed.split(RegExp(r'[/\\]'));
      final name = segments.isNotEmpty && segments.last.isNotEmpty
          ? segments.last
          : 'document';
      return OpenedDocument(name: name, kind: kind, localPath: file.path);
    }
    return null;
  }

  static OpenedDocument? _fromPlatformMap(dynamic payload) {
    if (payload is! Map) return null;
    final path = payload['path'] as String?;
    final name = (payload['name'] as String?) ?? path ?? '';
    final kind = detectDocumentKind(name) ??
        (path != null ? detectDocumentKind(path) : null);
    if (path == null || kind == null) return null;
    return OpenedDocument(
      name: name.isEmpty ? 'document' : name,
      kind: kind,
      localPath: path,
    );
  }

  Future<OpenedDocument?> init({List<String> args = const []}) async {
    final fromCli = fromArgs(args);
    if (fromCli != null) return fromCli;

    if (!Platform.isAndroid) return null;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onFileOpened') {
        final doc = _fromPlatformMap(call.arguments);
        if (doc != null) _controller.add(doc);
      }
      return null;
    });

    try {
      final initial = await _channel.invokeMethod<dynamic>('consumeInitialFile');
      return _fromPlatformMap(initial);
    } catch (_) {
      return null;
    }
  }

  Future<void> dispose() => _controller.close();
}
