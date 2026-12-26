import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:streak/app/theme/app_tokens.dart';

class PdfOutlineEntry {
  const PdfOutlineEntry({
    required this.title,
    this.pageNumber,
    this.children = const [],
  });

  final String title;
  final int? pageNumber;
  final List<PdfOutlineEntry> children;
}

class PdfOutlineSheet extends StatelessWidget {
  const PdfOutlineSheet({
    super.key,
    required this.entries,
    required this.pageCount,
    required this.onSelectPage,
  });

  final List<PdfOutlineEntry> entries;
  final int pageCount;
  final ValueChanged<int> onSelectPage;

  List<({PdfOutlineEntry entry, int depth})> _flatten(
    List<PdfOutlineEntry> nodes, [
    int depth = 0,
  ]) {
    final result = <({PdfOutlineEntry entry, int depth})>[];
    for (final node in nodes) {
      result.add((entry: node, depth: depth));
      if (node.children.isNotEmpty) {
        result.addAll(_flatten(node.children, depth + 1));
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final flat = _flatten(entries);
    final scheme = context.colors;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '文档目录',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                if (pageCount > 0) ...[
                  const SizedBox(height: 3),
                  Text(
                    '共 $pageCount 页 · 点击章节跳转',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.tokens.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (flat.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.listTree,
                      size: 32, color: context.tokens.muted),
                  const SizedBox(height: 10),
                  Text(
                    '当前 PDF 未包含目录（大纲）信息',
                    style: TextStyle(color: context.tokens.muted),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                itemCount: flat.length,
                itemBuilder: (context, index) {
                  final row = flat[index];
                  final page = row.entry.pageNumber;
                  final valid = page != null &&
                      page >= 1 &&
                      (pageCount <= 0 || page <= pageCount);
                  final indent = (row.depth.clamp(0, 5)) * 16.0;
                  return ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: EdgeInsets.only(
                      left: 12 + indent,
                      right: 12,
                    ),
                    title: Text(
                      row.entry.title.trim().isEmpty
                          ? '未命名章节'
                          : row.entry.title.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: row.depth == 0 ? 14.5 : 13.5,
                        fontWeight:
                            row.depth == 0 ? FontWeight.w700 : FontWeight.w500,
                        color: valid ? scheme.onSurface : context.tokens.muted,
                      ),
                    ),
                    trailing: page == null
                        ? null
                        : Text(
                            'P.$page',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.tokens.muted,
                            ),
                          ),
                    onTap: valid ? () => onSelectPage(page) : null,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
