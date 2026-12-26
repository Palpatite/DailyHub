import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/tools/data/opened_document.dart';
import 'package:streak/features/tools/data/reader_prefs.dart';
import 'package:streak/features/tools/pages/pdf_viewer_page.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v2_t3_');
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

  group('ReaderPrefs', () {
    test('deduplicates recent documents, caps at 6, and supports clear', () async {
      for (var i = 1; i <= 8; i++) {
        await ReaderPrefs.recordRecent(
          OpenedDocument(
            path: '/docs/book_$i.pdf',
            name: 'book_$i.pdf',
            kind: DocumentKind.pdf,
          ),
        );
      }
      final recent = ReaderPrefs.recentDocuments();
      expect(recent.length, 6);
      expect(recent.first.name, 'book_8.pdf');
      expect(recent.last.name, 'book_3.pdf');

      // Re-opening book_4 promotes it to top without duplicating
      await ReaderPrefs.recordRecent(
        const OpenedDocument(
          path: '/docs/book_4.pdf',
          name: 'book_4.pdf',
          kind: DocumentKind.pdf,
        ),
      );
      final promoted = ReaderPrefs.recentDocuments();
      expect(promoted.length, 6);
      expect(promoted.first.name, 'book_4.pdf');

      await ReaderPrefs.clearRecent();
      expect(ReaderPrefs.recentDocuments(), isEmpty);
    });

    test('persists PDF last page and Markdown font size', () async {
      expect(ReaderPrefs.pdfPage('/docs/rf.pdf'), 1);
      await ReaderPrefs.savePdfPage('/docs/rf.pdf', 128);
      expect(ReaderPrefs.pdfPage('/docs/rf.pdf'), 128);

      expect(ReaderPrefs.markdownFontSize(), 15.5);
      await ReaderPrefs.saveMarkdownFontSize(18.5);
      expect(ReaderPrefs.markdownFontSize(), 18.5);
    });
  });

  testWidgets('PdfViewerPage night invert defaults to OFF even in dark theme and toggles manually',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(const Color(0xFF7C3AED), 0),
      home: const PdfViewerPage(
        title: 'sample.pdf',
        filePath: '/nonexistent/sample.pdf',
      ),
    ));
    await tester.pump();

    // Even in dark theme, night invert MUST default to OFF (manual only).
    expect(find.byTooltip('开启夜间反色'), findsOneWidget);
    expect(find.byTooltip('关闭夜间反色'), findsNothing);

    await tester.tap(find.byTooltip('开启夜间反色'));
    await tester.pump();
    expect(find.byTooltip('关闭夜间反色'), findsOneWidget);
  });
}
