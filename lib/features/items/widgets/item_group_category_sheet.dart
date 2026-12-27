import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:streak/app/theme/app_palette.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/habits/data/category.dart';
import 'package:streak/features/habits/widgets/color_picker.dart';
import 'package:streak/features/items/data/item_group_category.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:uuid/uuid.dart';

Future<ItemGroupCategory?> showItemGroupCategorySheet(
  BuildContext context, {
  required ItemCategory scope,
  ItemGroupCategory? initial,
}) {
  return showModalBottomSheet<ItemGroupCategory>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ItemGroupCategorySheet(scope: scope, initial: initial),
  );
}

class _ItemGroupCategorySheet extends StatefulWidget {
  const _ItemGroupCategorySheet({
    required this.scope,
    this.initial,
  });

  final ItemCategory scope;
  final ItemGroupCategory? initial;

  @override
  State<_ItemGroupCategorySheet> createState() =>
      _ItemGroupCategorySheetState();
}

class _ItemGroupCategorySheetState extends State<_ItemGroupCategorySheet> {
  static const _iconPreviewCount = 16;

  late final TextEditingController _nameCtrl;
  late Color _color;
  late String _icon;
  bool _showAllIcons = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final init = widget.initial;
    _nameCtrl = TextEditingController(text: init?.name ?? '');
    _color = init?.color ?? AppPalette.brand;
    _icon = init?.icon ?? ItemGroupCategory.defaultIconFor(widget.scope);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  List<String> get _visibleIcons {
    final all = CategoryIcons.names;
    if (_showAllIcons || all.length <= _iconPreviewCount) return all;
    final preview = all.take(_iconPreviewCount).toList();
    if (!preview.contains(_icon) && all.contains(_icon)) {
      preview[preview.length - 1] = _icon;
    }
    return preview;
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = '请输入分类名称');
      return;
    }
    final init = widget.initial;
    final result = ItemGroupCategory(
      id: init?.id ?? const Uuid().v4(),
      scope: widget.scope,
      name: name,
      colorValue: _color.toARGB32(),
      icon: _icon,
      order: init?.order ?? 0,
      updatedAt: DateTime.now(),
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(
              widget.initial == null
                  ? '新建${widget.scope.label}分类'
                  : '编辑分类',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              autofocus: widget.initial == null,
              decoration: InputDecoration(
                labelText: '分类名称',
                errorText: _nameError,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 16),
            Text('图标', style: sheetLabelStyle(context)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final name in _visibleIcons)
                  GestureDetector(
                    onTap: () => setState(() => _icon = name),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: _icon == name
                            ? _color.withValues(alpha: 0.16)
                            : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: _icon == name
                            ? Border.all(color: _color, width: 1.6)
                            : null,
                      ),
                      child: Icon(
                        CategoryIcons.resolve(name),
                        size: 19,
                        color: _icon == name ? _color : context.tokens.muted,
                      ),
                    ),
                  ),
                if (!_showAllIcons &&
                    CategoryIcons.names.length > _iconPreviewCount)
                  GestureDetector(
                    onTap: () => setState(() => _showAllIcons = true),
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '更多',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: context.tokens.muted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('颜色', style: sheetLabelStyle(context)),
            const SizedBox(height: 8),
            ColorPicker(
              selected: _color,
              onSelected: (c) => setState(() => _color = c),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(widget.initial == null ? '创建分类' : '保存修改'),
            ),
          ],
        ),
      ),
    );
  }
}
