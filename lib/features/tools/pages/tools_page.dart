import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:daily_hub/features/tools/pages/markdown_viewer_page.dart';
import 'package:daily_hub/features/tools/pages/pdf_viewer_page.dart';
import 'package:file_picker/file_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

void openDocumentViewer(NavigatorState navigator, OpenedDocument doc) {
  final page = doc.kind == DocumentKind.markdown
      ? MarkdownViewerPage(document: doc)
      : PdfViewerPage(document: doc);
  navigator.push(MaterialPageRoute<void>(builder: (_) => page));
}

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  Future<void> _pickAndOpen(
    BuildContext context, {
    required DocumentKind kind,
  }) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions:
            kind == DocumentKind.markdown ? ['md', 'markdown'] : ['pdf'],
        withData: false,
      );
      if (result == null || result.files.isEmpty || !context.mounted) return;
      final file = result.files.first;
      if (file.path == null && file.bytes == null) return;
      final detected = detectDocumentKind(file.name) ??
          (file.path != null ? detectDocumentKind(file.path!) : null);
      if (detected == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('暂不支持该文件格式，请选择 .md 或 .pdf 文件')),
        );
        return;
      }
      final doc = OpenedDocument(
        name: file.name,
        kind: detected,
        localPath: file.path,
        bytes: file.bytes,
      );
      openDocumentViewer(Navigator.of(context), doc);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法打开所选文件，请重试')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          title: Text('随手工具'),
          floating: true,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          sliver: SliverList.list(
            children: [
              _ToolEntryCard(
                icon: LucideIcons.fileCode2,
                color: accent,
                title: '打开 Markdown 文件',
                subtitle: '纯查看器阅读 .md / .markdown，自动适配深浅主题与字号调节',
                onTap: () => _pickAndOpen(context, kind: DocumentKind.markdown),
              ),
              const SizedBox(height: 14),
              _ToolEntryCard(
                icon: LucideIcons.bookOpenText,
                color: tokens.info,
                title: '打开 PDF 文件',
                subtitle: '支持缩放、页码定位与嵌套章节目录（TOC）一键跳转',
                onTap: () => _pickAndOpen(context, kind: DocumentKind.pdf),
              ),
              const SizedBox(height: 16),
              HubCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.info, size: 17, color: tokens.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '纯查看器模式：也可直接从手机文件管理器/微信或 Windows 拖拽选择「用 DailyHub 打开」，本软件不管理也不上传你的文档库。',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: tokens.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToolEntryCard extends StatelessWidget {
  const _ToolEntryCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return HubCard(
      onTap: onTap,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: tokens.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(LucideIcons.chevronRight, size: 18, color: tokens.muted),
        ],
      ),
    );
  }
}
