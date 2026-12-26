import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/features/tools/data/reader_prefs.dart';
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
  static const _invertMatrix = <double>[
    -0.88, 0, 0, 0, 232,
    0, -0.88, 0, 0, 232,
    0, 0, -0.86, 0, 228,
    0, 0, 0, 1, 0,
  ];

  final _controller = PdfViewerController();
  List<PdfOutlineEntry> _outline = const [];
  int _pageCount = 0;
  int _currentPage = 1;
  bool _nightInvert = false;
  bool _restoredInitialPage = false;
  String? _error;

  late final int _initialSavedPage;

  @override
  void initState() {
    super.initState();
    _initialSavedPage = ReaderPrefs.pdfPage(widget.filePath);
    _currentPage = _initialSavedPage;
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

    if (!_restoredInitialPage && pages > 0) {
      _restoredInitialPage = true;
      final saved = _initialSavedPage.clamp(1, pages);
      if (saved > 1 && _controller.isReady) {
        unawaited(_controller.goToPage(pageNumber: saved));
      } else {
        unawaited(ReaderPrefs.savePdfPage(widget.filePath, _currentPage));
      }
    }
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
            _jumpToPage(page);
          },
        ),
      ),
    );
  }

  void _jumpToPage(int page) {
    if (_controller.isReady && page >= 1 && page <= _pageCount) {
      _controller.goToPage(pageNumber: page);
    }
  }

  Future<void> _showJumpDialog() async {
    if (_pageCount <= 0) return;
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _JumpPageDialog(
        currentPage: _currentPage,
        pageCount: _pageCount,
      ),
    );
    if (target != null) _jumpToPage(target);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    Widget viewer = PdfViewer.file(
      widget.filePath,
      controller: _controller,
      params: PdfViewerParams(
        backgroundColor: _nightInvert
            ? const Color(0xFF141418)
            : scheme.surfaceContainerLowest,
        onViewerReady: (document, _) => _onDocumentLoaded(document),
        onPageChanged: (page) {
          if (page != null && mounted) {
            setState(() => _currentPage = page);
            if (_restoredInitialPage) {
              unawaited(ReaderPrefs.savePdfPage(widget.filePath, page));
            }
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
    );

    if (_nightInvert) {
      viewer = ColorFiltered(
        colorFilter: const ColorFilter.matrix(_invertMatrix),
        child: viewer,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _pageCount > 0 ? _showJumpDialog : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              if (_pageCount > 0)
                Text(
                  '第 $_currentPage / $_pageCount 页 · 点击跳页',
                  style: TextStyle(fontSize: 11.5, color: context.tokens.muted),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: _nightInvert ? '关闭夜间反色' : '开启夜间反色',
            onPressed: () => setState(() => _nightInvert = !_nightInvert),
            icon: Icon(
              _nightInvert ? LucideIcons.sun : LucideIcons.moon,
              size: 19,
            ),
          ),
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
          : viewer,
    );
  }
}

class _JumpPageDialog extends StatefulWidget {
  const _JumpPageDialog({
    required this.currentPage,
    required this.pageCount,
  });

  final int currentPage;
  final int pageCount;

  @override
  State<_JumpPageDialog> createState() => _JumpPageDialogState();
}

class _JumpPageDialogState extends State<_JumpPageDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: '${widget.currentPage}');
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_ctrl.text.trim());
    if (parsed == null || parsed < 1 || parsed > widget.pageCount) {
      setState(() => _error = '请输入 1 ~ ${widget.pageCount} 之间的页码');
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('跳转到指定页码'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: '页码 (1 ~ ${widget.pageCount})',
          errorText: _error,
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('跳转'),
        ),
      ],
    );
  }
}
