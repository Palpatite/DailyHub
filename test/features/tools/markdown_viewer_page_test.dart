import 'dart:typed_data';

import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/app/theme/app_theme.dart';
import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:daily_hub/features/tools/pages/markdown_viewer_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders markdown headings/body and adjusts font size', (tester) async {
    const doc = OpenedDocument(
      name: 'note.md',
      kind: DocumentKind.markdown,
      markdownText: '# 每日笔记\n\n- 第一项\n- 第二项\n\n```dart\nprint(1);\n```',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(AppPalette.brand),
        home: const MarkdownViewerPage(document: doc),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('note.md'), findsOneWidget);
    expect(find.text('每日笔记'), findsOneWidget);
    expect(find.text('第一项'), findsOneWidget);

    await tester.tap(find.byTooltip('增大字号'));
    await tester.pumpAndSettle();
    expect(find.text('17'), findsOneWidget);

    await tester.tap(find.byTooltip('减小字号'));
    await tester.pumpAndSettle();
    expect(find.text('16'), findsOneWidget);
  });

  testWidgets('decodes malformed UTF-8 bytes without crashing', (tester) async {
    final doc = OpenedDocument(
      name: 'broken.md',
      kind: DocumentKind.markdown,
      bytes: Uint8List.fromList([0x23, 0x20, 0x48, 0x69, 0xFF, 0xFE]),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppPalette.brand),
        home: MarkdownViewerPage(document: doc),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('broken.md'), findsOneWidget);
  });
}
