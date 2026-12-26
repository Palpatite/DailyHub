import 'dart:convert';
import 'dart:io';

import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class MarkdownViewerPage extends StatefulWidget {
  const MarkdownViewerPage({super.key, required this.document});

  final OpenedDocument document;

  @override
  State<MarkdownViewerPage> createState() => _MarkdownViewerPageState();
}

class _MarkdownViewerPageState extends State<MarkdownViewerPage> {
  double _fontSize = 16;
  String? _content;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadContent();
  }

  Future<void> _loadContent() async {
    final doc = widget.document;
    if (doc.markdownText != null) {
      _content = doc.markdownText;
      return;
    }
    if (doc.bytes != null) {
      _content = utf8.decode(doc.bytes!, allowMalformed: true);
      return;
    }
    if (doc.localPath != null) {
      try {
        final rawBytes = await File(doc.localPath!).readAsBytes();
        if (!mounted) return;
        setState(() {
          _content = utf8.decode(rawBytes, allowMalformed: true);
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _error = '无法读取该 Markdown 文件');
      }
      return;
    }
    _error = '文档内容为空';
  }

  void _changeFontSize(double delta) {
    setState(() {
      _fontSize = (_fontSize + delta).clamp(13.0, 22.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final tokens = context.tokens;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.document.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: '减小字号',
            onPressed: _fontSize <= 13 ? null : () => _changeFontSize(-1),
            icon: const Icon(LucideIcons.minus, size: 17),
          ),
          Center(
            child: Text(
              _fontSize.toInt().toString(),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: tokens.muted,
              ),
            ),
          ),
          IconButton(
            tooltip: '增大字号',
            onPressed: _fontSize >= 22 ? null : () => _changeFontSize(1),
            icon: const Icon(LucideIcons.plus, size: 17),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _buildBody(context, scheme, tokens),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ColorScheme scheme,
    AppTokens tokens,
  ) {
    if (_error != null) {
      return Center(
        child: Text(_error!, style: TextStyle(color: tokens.muted)),
      );
    }
    final data = _content;
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final sheet = MarkdownStyleSheet(
      p: TextStyle(
        fontSize: _fontSize,
        height: 1.65,
        color: scheme.onSurface,
      ),
      h1: TextStyle(
        fontSize: _fontSize + 8,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
      h2: TextStyle(
        fontSize: _fontSize + 5,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      h3: TextStyle(
        fontSize: _fontSize + 2,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      listBullet: TextStyle(
        fontSize: _fontSize,
        color: scheme.primary,
      ),
      a: TextStyle(
        color: scheme.primary,
        decoration: TextDecoration.underline,
      ),
      code: TextStyle(
        fontSize: _fontSize - 1.5,
        color: scheme.onSurface,
        backgroundColor: tokens.elevated,
        fontFamily: 'monospace',
      ),
      codeblockPadding: const EdgeInsets.all(14),
      codeblockDecoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.cardBorder),
      ),
      blockquote: TextStyle(
        fontSize: _fontSize,
        color: tokens.muted,
        height: 1.6,
      ),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: scheme.primary, width: 3)),
      ),
      blockquotePadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      tableHead: TextStyle(
        fontSize: _fontSize - 1,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      tableBody: TextStyle(
        fontSize: _fontSize - 1,
        color: scheme.onSurface,
      ),
      tableBorder: TableBorder.all(color: tokens.cardBorder),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.cardBorder)),
      ),
    );

    final localPath = widget.document.localPath;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Markdown(
          data: data,
          selectable: true,
          imageDirectory: localPath != null ? File(localPath).parent.path : null,
          onTapLink: (text, href, title) {
            if (href == null || href.isEmpty) return;
            Clipboard.setData(ClipboardData(text: href));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('已复制链接：$href')),
            );
          },
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          styleSheet: sheet,
        ),
      ),
    );
  }
}
