import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/features/tools/data/reader_prefs.dart';
import 'package:url_launcher/url_launcher.dart';

class MarkdownViewerPage extends StatefulWidget {
  const MarkdownViewerPage({
    super.key,
    required this.title,
    this.filePath,
    this.initialMarkdown,
  });

  final String title;
  final String? filePath;
  final String? initialMarkdown;

  @override
  State<MarkdownViewerPage> createState() => _MarkdownViewerPageState();
}

class _MarkdownViewerPageState extends State<MarkdownViewerPage> {
  static const double _minFont = 13;
  static const double _maxFont = 22;

  double _fontSize = 15.5;
  String? _content;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fontSize = ReaderPrefs.markdownFontSize();
    if (widget.initialMarkdown != null) {
      _content = widget.initialMarkdown;
      _loading = false;
    } else {
      _loadFile();
    }
  }

  Future<void> _loadFile() async {
    final path = widget.filePath;
    if (path == null || path.isEmpty) {
      setState(() {
        _error = '无效的文件路径';
        _loading = false;
      });
      return;
    }
    try {
      final file = File(path);
      if (!file.existsSync()) {
        setState(() {
          _error = '找不到文件：$path';
          _loading = false;
        });
        return;
      }
      final bytes = await file.readAsBytes();
      final decoded = const Utf8Decoder(allowMalformed: true).convert(bytes);
      if (!mounted) return;
      setState(() {
        _content = decoded;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '读取 Markdown 失败：$e';
        _loading = false;
      });
    }
  }

  void _stepFont(double delta) {
    final next = (_fontSize + delta).clamp(_minFont, _maxFont);
    setState(() => _fontSize = next);
    unawaited(ReaderPrefs.saveMarkdownFontSize(next));
  }

  Future<void> _handleLink(String? href) async {
    if (href == null || href.trim().isEmpty) return;
    final uri = Uri.tryParse(href.trim());
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      try {
        final opened =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (opened) return;
      } catch (_) {
        // Fall through to clipboard copy.
      }
    }
    await Clipboard.setData(ClipboardData(text: href));
    if (mounted) AppSnackbar.info(context, '已复制链接：$href');
  }

  MarkdownStyleSheet _styleSheet(BuildContext context) {
    final scheme = context.colors;
    final base = TextStyle(
      fontSize: _fontSize,
      height: 1.65,
      color: scheme.onSurface,
    );
    return MarkdownStyleSheet(
      p: base,
      a: base.copyWith(
        color: scheme.primary,
        decoration: TextDecoration.underline,
      ),
      h1: base.copyWith(
        fontSize: _fontSize + 9,
        fontWeight: FontWeight.w800,
        height: 1.35,
      ),
      h2: base.copyWith(
        fontSize: _fontSize + 6,
        fontWeight: FontWeight.w800,
        height: 1.35,
      ),
      h3: base.copyWith(
        fontSize: _fontSize + 3,
        fontWeight: FontWeight.w700,
        height: 1.4,
      ),
      h4: base.copyWith(
        fontSize: _fontSize + 1,
        fontWeight: FontWeight.w700,
      ),
      listBullet: base.copyWith(color: scheme.primary),
      blockquote: base.copyWith(color: context.tokens.muted),
      blockquoteDecoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        border: Border(left: BorderSide(color: scheme.primary, width: 3.5)),
        borderRadius: BorderRadius.circular(8),
      ),
      code: TextStyle(
        fontSize: _fontSize - 1.5,
        fontFamily: 'monospace',
        color: scheme.primary,
        backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
      ),
      codeblockDecoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: '缩小字号',
            onPressed: _fontSize <= _minFont ? null : () => _stepFont(-1.5),
            icon: const Icon(LucideIcons.aArrowDown, size: 19),
          ),
          IconButton(
            tooltip: '放大字号',
            onPressed: _fontSize >= _maxFont ? null : () => _stepFont(1.5),
            icon: const Icon(LucideIcons.aArrowUp, size: 19),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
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
              : SelectionArea(
                  child: Markdown(
                    data: _content ?? '',
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 48),
                    styleSheet: _styleSheet(context),
                    onTapLink: (_, href, __) => _handleLink(href),
                  ),
                ),
    );
  }
}
