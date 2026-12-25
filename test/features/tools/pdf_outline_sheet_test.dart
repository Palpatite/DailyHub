import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/app/theme/app_theme.dart';
import 'package:daily_hub/features/tools/widgets/pdf_outline_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders nested outline entries and invokes onSelect', (tester) async {
    const entries = [
      OutlineItem(
        title: '第一章 引言',
        pageNumber: 1,
        children: [
          OutlineItem(title: '1.1 背景', pageNumber: 3),
        ],
      ),
      OutlineItem(title: '第二章 架构', pageNumber: 12),
    ];

    OutlineItem? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(AppPalette.brand),
        home: Scaffold(
          body: PdfOutlineSheetContent(
            entries: entries,
            pageCount: 25,
            onSelectOutline: (item) => tapped = item,
            onJumpToPage: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('第一章 引言'), findsOneWidget);
    expect(find.text('1.1 背景'), findsOneWidget);
    expect(find.text('第二章 架构'), findsOneWidget);

    await tester.tap(find.text('1.1 背景'));
    await tester.pumpAndSettle();
    expect(tapped?.pageNumber, 3);
  });

  testWidgets('shows friendly fallback when no outline and validates page jump bounds', (tester) async {
    int? jumpedPage;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppPalette.brand),
        home: Scaffold(
          body: PdfOutlineSheetContent(
            entries: const [],
            pageCount: 10,
            onSelectOutline: (_) {},
            onJumpToPage: (p) => jumpedPage = p,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('无内置目录'), findsOneWidget);

    // Out-of-bounds page rejected
    await tester.enterText(find.byType(TextField), '99');
    await tester.tap(find.text('跳转'));
    await tester.pumpAndSettle();
    expect(jumpedPage, isNull);
    expect(find.text('请输入 1 ~ 10 之间的页码'), findsOneWidget);

    // Valid page accepted
    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.text('跳转'));
    await tester.pumpAndSettle();
    expect(jumpedPage, 5);
  });
}
