import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/routing/app_navigator.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/features/tools/data/opened_document.dart';
import 'package:streak/features/tools/data/reader_prefs.dart';
import 'package:streak/features/tools/pages/markdown_viewer_page.dart';
import 'package:streak/features/tools/pages/pdf_viewer_page.dart';

class DocumentOpener {
  const DocumentOpener._();

  static Future<void> pickAndOpen(BuildContext context) async {
    final recent = ReaderPrefs.recentDocuments();
    if (recent.isEmpty) {
      await _pickFromSystem(context);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _RecentDocsSheet(
        recent: recent,
        onPickNew: () {
          Navigator.of(sheetContext).pop();
          _pickFromSystem(context);
        },
        onOpenRecent: (doc) {
          Navigator.of(sheetContext).pop();
          _openDocument(context, doc);
        },
        onClear: () async {
          await ReaderPrefs.clearRecent();
          if (sheetContext.mounted) Navigator.of(sheetContext).pop();
        },
      ),
    );
  }

  static Future<void> _pickFromSystem(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: '选择 PDF 或 Markdown 文件',
        type: Platform.isAndroid ? FileType.any : FileType.custom,
        allowedExtensions:
            Platform.isAndroid ? null : const ['pdf', 'md', 'markdown'],
      );
      final file = result?.files.singleOrNull;
      final path = file?.path;
      if (path == null || path.isEmpty || !context.mounted) return;
      final name = file!.name;
      final kind =
          OpenedDocument.detectKind(name) ?? OpenedDocument.detectKind(path);
      if (kind == null) {
        AppSnackbar.warning(context, '仅支持打开 PDF 或 Markdown (.md) 文件');
        return;
      }
      await _openDocument(
        context,
        OpenedDocument(path: path, name: name, kind: kind),
      );
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, '打开文件失败：$e');
    }
  }

  static Future<void> _openDocument(
    BuildContext context,
    OpenedDocument doc,
  ) async {
    if (!File(doc.path).existsSync()) {
      if (context.mounted) AppSnackbar.warning(context, '文件已移动或不存在：${doc.name}');
      return;
    }
    await ReaderPrefs.recordRecent(doc);
    if (!context.mounted) return;
    if (doc.kind == DocumentKind.markdown) {
      await AppNavigator.push(
        MarkdownViewerPage(title: doc.name, filePath: doc.path),
      );
    } else {
      await AppNavigator.push(
        PdfViewerPage(title: doc.name, filePath: doc.path),
      );
    }
  }
}

class _RecentDocsSheet extends StatelessWidget {
  const _RecentDocsSheet({
    required this.recent,
    required this.onPickNew,
    required this.onOpenRecent,
    required this.onClear,
  });

  final List<OpenedDocument> recent;
  final VoidCallback onPickNew;
  final ValueChanged<OpenedDocument> onOpenRecent;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: onPickNew,
              icon: const Icon(LucideIcons.folderOpen, size: 18),
              label: const Text('选择本地 PDF / Markdown 文件'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  '最近阅读',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.tokens.muted,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onClear,
                  child: const Text('清空'),
                ),
              ],
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: recent.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.3),
                ),
                itemBuilder: (context, index) {
                  final doc = recent[index];
                  final isPdf = doc.kind == DocumentKind.pdf;
                  final savedPage = isPdf ? ReaderPrefs.pdfPage(doc.path) : 0;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        isPdf ? LucideIcons.bookOpen : LucideIcons.fileText,
                        size: 18,
                        color: scheme.primary,
                      ),
                    ),
                    title: Text(
                      doc.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      isPdf && savedPage > 1
                          ? 'PDF · 上次读到第 $savedPage 页'
                          : (isPdf ? 'PDF 文档' : 'Markdown 文档'),
                      style:
                          TextStyle(fontSize: 12, color: context.tokens.muted),
                    ),
                    onTap: () => onOpenRecent(doc),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
