import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/features/tools/widgets/pdf_outline_sheet.dart';

class PdfViewerPage extends StatefulWidget {
  const PdfViewerPage({
    super.key,
    required this.title,
    required this.filePath,
  });

  final String title;
  final String filePath;

  @override
  State<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends State<PdfViewerPage> {
  final _controller = PdfViewerController();
  List<PdfOutlineEntry> _outline = const [];
  int _pageCount = 0;
  int _currentPage = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!File(widget.filePath).existsSync()) {
      _error = '找不到 PDF 文件：${widget.filePath}';
    }
  }

  List<PdfOutlineEntry> _convertOutline(List<PdfOutlineNode> nodes) => [
        for (final node in nodes)
          PdfOutlineEntry(
            title: node.title,
            pageNumber: node.dest?.pageNumber,
            children: _convertOutline(node.children),
          ),
      ];

  Future<void> _onDocumentLoaded(PdfDocument document) async {
    final pages = document.pages.length;
    List<PdfOutlineEntry> converted = const [];
    try {
      final raw = await document.loadOutline();
      converted = _convertOutline(raw);
    } catch (_) {
      converted = const [];
    }
    if (!mounted) return;
    setState(() {
      _pageCount = pages;
      _outline = converted;
    });
  }

  Future<void> _showOutline() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
        ),
        child: PdfOutlineSheet(
          entries: _outline,
          pageCount: _pageCount,
          onSelectPage: (page) {
            Navigator.of(sheetContext).pop();
            if (_controller.isReady && page >= 1 && page <= _pageCount) {
              _controller.goToPage(pageNumber: page);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (_pageCount > 0)
              Text(
                '第 $_currentPage / $_pageCount 页',
                style: TextStyle(fontSize: 11.5, color: context.tokens.muted),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '目录',
            onPressed: _error == null ? _showOutline : null,
            icon: const Icon(LucideIcons.listTree, size: 20),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.tokens.danger),
                ),
              ),
            )
          : PdfViewer.file(
              widget.filePath,
              controller: _controller,
              params: PdfViewerParams(
                backgroundColor: scheme.surfaceContainerLowest,
                onViewerReady: (document, _) => _onDocumentLoaded(document),
                onPageChanged: (page) {
                  if (page != null && mounted) {
                    setState(() => _currentPage = page);
                  }
                },
                errorBannerBuilder: (context, error, _, __) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '无法加载 PDF：$error',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.tokens.danger),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
