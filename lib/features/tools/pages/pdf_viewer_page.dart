import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:daily_hub/features/tools/widgets/pdf_outline_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

class PdfViewerPage extends StatefulWidget {
  const PdfViewerPage({super.key, required this.document});

  final OpenedDocument document;

  @override
  State<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends State<PdfViewerPage> {
  final _controller = PdfViewerController();
  List<OutlineItem> _outline = const [];
  int _currentPage = 1;
  int _pageCount = 0;

  List<OutlineItem> _mapNodes(List<PdfOutlineNode> nodes) {
    return [
      for (final node in nodes)
        OutlineItem(
          title: node.title.trim().isEmpty ? '未命名章节' : node.title.trim(),
          pageNumber: node.dest?.pageNumber,
          payload: node.dest,
          children: _mapNodes(node.children),
        ),
    ];
  }

  Future<void> _onViewerReady(
    PdfDocument document,
    PdfViewerController controller,
  ) async {
    final pageCount = document.pages.length;
    List<OutlineItem> mapped = const [];
    try {
      final rawOutline = await document.loadOutline();
      mapped = _mapNodes(rawOutline);
    } catch (_) {
      mapped = const [];
    }
    if (!mounted) return;
    setState(() {
      _pageCount = pageCount;
      _outline = mapped;
    });
  }

  void _openOutline() {
    showPdfOutlineSheet(
      context: context,
      entries: _outline,
      pageCount: _pageCount,
      onSelectOutline: (item) {
        final dest = item.payload;
        if (dest is PdfDest) {
          _controller.goToDest(dest);
        } else if (item.pageNumber != null) {
          _controller.goToPage(pageNumber: item.pageNumber!);
        }
      },
      onJumpToPage: (page) {
        _controller.goToPage(pageNumber: page);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final doc = widget.document;

    final params = PdfViewerParams(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      onViewerReady: _onViewerReady,
      onPageChanged: (page) {
        if (page != null && mounted) {
          setState(() => _currentPage = page);
        }
      },
    );

    Widget viewer;
    if (doc.localPath != null) {
      viewer = PdfViewer.file(
        doc.localPath!,
        controller: _controller,
        params: params,
      );
    } else if (doc.bytes != null) {
      viewer = PdfViewer.data(
        doc.bytes!,
        sourceName: doc.name,
        controller: _controller,
        params: params,
      );
    } else {
      viewer = Center(
        child: Text('无法加载 PDF 文档', style: TextStyle(color: tokens.muted)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          doc.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_pageCount > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  '$_currentPage / $_pageCount',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.muted,
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: '目录与跳转',
            onPressed: _pageCount > 0 ? _openOutline : null,
            icon: const Icon(LucideIcons.listTree, size: 19),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: viewer,
    );
  }
}
