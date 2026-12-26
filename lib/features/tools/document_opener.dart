import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:streak/core/routing/app_navigator.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/features/tools/data/opened_document.dart';
import 'package:streak/features/tools/pages/markdown_viewer_page.dart';
import 'package:streak/features/tools/pages/pdf_viewer_page.dart';

class DocumentOpener {
  const DocumentOpener._();

  static Future<void> pickAndOpen(BuildContext context) async {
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
      final kind = OpenedDocument.detectKind(name) ??
          OpenedDocument.detectKind(path);
      if (kind == null) {
        AppSnackbar.warning(context, '仅支持打开 PDF 或 Markdown (.md) 文件');
        return;
      }
      if (kind == DocumentKind.markdown) {
        await AppNavigator.push(
          MarkdownViewerPage(title: name, filePath: path),
        );
      } else {
        await AppNavigator.push(
          PdfViewerPage(title: name, filePath: path),
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, '打开文件失败：$e');
    }
  }
}
