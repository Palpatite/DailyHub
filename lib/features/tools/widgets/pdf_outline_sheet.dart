import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_button.dart';
import 'package:daily_hub/core/widgets/hub_sheet.dart';
import 'package:material_ui/material_ui.dart';

class OutlineItem {
  const OutlineItem({
    required this.title,
    this.pageNumber,
    this.payload,
    this.children = const [],
  });

  final String title;
  final int? pageNumber;
  final Object? payload;
  final List<OutlineItem> children;
}

Future<void> showPdfOutlineSheet({
  required BuildContext context,
  required List<OutlineItem> entries,
  required int pageCount,
  required ValueChanged<OutlineItem> onSelectOutline,
  required ValueChanged<int> onJumpToPage,
}) {
  return showHubSheet<void>(
    context: context,
    title: '文档目录与页码跳转',
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.62,
      child: PdfOutlineSheetContent(
        entries: entries,
        pageCount: pageCount,
        onSelectOutline: (item) {
          Navigator.of(context).pop();
          onSelectOutline(item);
        },
        onJumpToPage: (page) {
          Navigator.of(context).pop();
          onJumpToPage(page);
        },
      ),
    ),
  );
}

class PdfOutlineSheetContent extends StatefulWidget {
  const PdfOutlineSheetContent({
    super.key,
    required this.entries,
    required this.pageCount,
    required this.onSelectOutline,
    required this.onJumpToPage,
  });

  final List<OutlineItem> entries;
  final int pageCount;
  final ValueChanged<OutlineItem> onSelectOutline;
  final ValueChanged<int> onJumpToPage;

  @override
  State<PdfOutlineSheetContent> createState() => _PdfOutlineSheetContentState();
}

class _PdfOutlineSheetContentState extends State<PdfOutlineSheetContent> {
  final _pageCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _jump() {
    final parsed = int.tryParse(_pageCtrl.text.trim());
    if (parsed == null || parsed < 1 || parsed > widget.pageCount) {
      setState(() => _error = '请输入 1 ~ ${widget.pageCount} 之间的页码');
      return;
    }
    setState(() => _error = null);
    widget.onJumpToPage(parsed);
  }

  List<({OutlineItem item, int depth})> _flatten(
    List<OutlineItem> nodes, [
    int depth = 0,
  ]) {
    final flat = <({OutlineItem item, int depth})>[];
    for (final node in nodes) {
      flat.add((item: node, depth: depth));
      if (node.children.isNotEmpty) {
        flat.addAll(_flatten(node.children, depth + 1));
      }
    }
    return flat;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final flat = _flatten(widget.entries);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.pageCount > 0) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _pageCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: '输入页码（1 ~ ${widget.pageCount}）',
                    errorText: _error,
                  ),
                  onSubmitted: (_) => _jump(),
                ),
              ),
              const SizedBox(width: 10),
              HubButton(label: '跳转', onPressed: _jump),
            ],
          ),
          const SizedBox(height: 14),
        ],
        Expanded(
          child: flat.isEmpty
              ? Center(
                  child: Text(
                    '该 PDF 无内置目录，可直接在上方输入页码快速跳转',
                    style: TextStyle(color: tokens.muted, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.separated(
                  itemCount: flat.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color: tokens.cardBorder,
                  ),
                  itemBuilder: (context, index) {
                    final row = flat[index];
                    final indent = (row.depth.clamp(0, 4)) * 16.0;
                    return InkWell(
                      onTap: () => widget.onSelectOutline(row.item),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(4 + indent, 12, 4, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                row.item.title,
                                style: TextStyle(
                                  fontSize: row.depth == 0 ? 14.5 : 13.5,
                                  fontWeight: row.depth == 0
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (row.item.pageNumber != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                '${row.item.pageNumber}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: tokens.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
