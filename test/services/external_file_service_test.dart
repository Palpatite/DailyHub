import 'dart:io';

import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:daily_hub/services/external_file_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('detectDocumentKind recognizes md, markdown, and pdf case-insensitively', () {
    expect(detectDocumentKind('notes.md'), DocumentKind.markdown);
    expect(detectDocumentKind('README.MARKDOWN'), DocumentKind.markdown);
    expect(detectDocumentKind('manual.PDF'), DocumentKind.pdf);
    expect(detectDocumentKind('photo.png'), isNull);
    expect(detectDocumentKind(''), isNull);
  });

  test('ExternalFileService.fromArgs parses existing supported file and ignores invalid args', () async {
    final tempDir = await Directory.systemTemp.createTemp('daily_hub_ext_test_');
    try {
      final mdFile = File('${tempDir.path}${Platform.pathSeparator}hello.md');
      await mdFile.writeAsString('# Hello');

      final doc = ExternalFileService.fromArgs([mdFile.path]);
      expect(doc, isNotNull);
      expect(doc!.kind, DocumentKind.markdown);
      expect(doc.name, 'hello.md');
      expect(doc.localPath, mdFile.path);

      expect(ExternalFileService.fromArgs(['--flag-only']), isNull);
      expect(ExternalFileService.fromArgs(['${tempDir.path}/missing.pdf']), isNull);
    } finally {
      await tempDir.delete(recursive: true);
    }
  });
}
