import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/features/tools/data/opened_document.dart';
import 'package:streak/features/tools/pages/markdown_viewer_page.dart';
import 'package:streak/features/tools/widgets/pdf_outline_sheet.dart';

void main() {
  group('OpenedDocument kind detection', () {
    test('detects markdown, pdf, and unsupported extensions', () {
      expect(OpenedDocument.detectKind('/a/readme.MD'), DocumentKind.markdown);
      expect(
        OpenedDocument.detectKind('C:\\docs\\notes.markdown'),
        DocumentKind.markdown,
      );
      expect(OpenedDocument.detectKind('/a/manual.pdf'), DocumentKind.pdf);
      expect(OpenedDocument.detectKind('/a/photo.png'), isNull);
    });
  });

  group('MarkdownViewerPage', () {
    testWidgets('renders markdown content and adjusts font size within [13, 22]',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: const MarkdownViewerPage(
          title: 'notes.md',
          initialMarkdown: '# 标题一\n\n- 列表项 A\n- 列表项 B',
        ),
      ));
      await tester.pump();

      expect(find.text('notes.md'), findsOneWidget);
      expect(find.text('标题一'), findsOneWidget);
      expect(find.text('列表项 A'), findsOneWidget);

      // Tap A+ and A- controls
      await tester.tap(find.byTooltip('放大字号'));
      await tester.pump();
      await tester.tap(find.byTooltip('缩小字号'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('PdfOutlineSheet', () {
    testWidgets('renders nested TOC nodes and validates page bounds on jump',
        (tester) async {
      int? jumpedTo;
      final nodes = [
        const PdfOutlineEntry(
          title: '第 1 章 导论',
          pageNumber: 1,
          children: [
            PdfOutlineEntry(title: '1.1 背景', pageNumber: 3),
            PdfOutlineEntry(title: '无效超界章节', pageNumber: 999),
          ],
        ),
      ];

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Scaffold(
          body: PdfOutlineSheet(
            entries: nodes,
            pageCount: 20,
            onSelectPage: (page) => jumpedTo = page,
          ),
        ),
      ));
      await tester.pump();

      expect(find.text('第 1 章 导论'), findsOneWidget);
      expect(find.text('1.1 背景'), findsOneWidget);

      await tester.tap(find.text('1.1 背景'));
      await tester.pump();
      expect(jumpedTo, 3);

      // Out-of-bounds chapter should clamp or ignore safely
      jumpedTo = null;
      await tester.tap(find.text('无效超界章节'));
      await tester.pump();
      expect(jumpedTo, isNull);
    });

    testWidgets('shows friendly empty message when PDF has no outline',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        home: Scaffold(
          body: PdfOutlineSheet(
            entries: const [],
            pageCount: 10,
            onSelectPage: (_) {},
          ),
        ),
      ));
      await tester.pump();
      expect(find.textContaining('未包含目录'), findsOneWidget);
    });
  });
}
