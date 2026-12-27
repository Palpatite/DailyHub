import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/icons/habit_glyph.dart';
import 'package:streak/core/icons/habit_icons.dart';
import 'package:streak/core/widgets/photo_viewer.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/items/data/tracked_item.dart';

IconData defaultItemCategoryIcon(ItemCategory category) => switch (category) {
      ItemCategory.medicine => LucideIcons.pill,
      ItemCategory.electronics => LucideIcons.laptop,
      ItemCategory.consumable => LucideIcons.repeat,
      ItemCategory.subscription => LucideIcons.creditCard,
      ItemCategory.document => LucideIcons.idCard,
    };

class ItemIconAvatar extends StatelessWidget {
  const ItemIconAvatar({
    super.key,
    required this.item,
    required this.color,
    this.size = 34,
    this.iconSize = 17,
    this.enablePhotoPreview = true,
  });

  final TrackedItem item;
  final Color color;
  final double size;
  final double iconSize;
  final bool enablePhotoPreview;

  @override
  Widget build(BuildContext context) {
    final hasFile = item.hasPhoto && File(item.photoPath).existsSync();
    final scheme = context.colors;

    final badge = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: item.iconKey.isNotEmpty
              ? HabitGlyph(glyph: item.iconKey, size: iconSize, color: color)
              : Icon(
                  defaultItemCategoryIcon(item.category),
                  color: color,
                  size: iconSize,
                ),
        ),
        if (hasFile)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.surface, width: 1.5),
              ),
              child: Icon(
                LucideIcons.image,
                size: 8,
                color: scheme.onPrimary,
              ),
            ),
          ),
      ],
    );

    if (!enablePhotoPreview || !hasFile) return badge;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showPhotoViewer(
        context,
        [PhotoShot(path: item.photoPath, text: item.name)],
        0,
      ),
      child: badge,
    );
  }
}

Future<String?> showItemIconPicker(
  BuildContext context, {
  required String currentKey,
  required ItemCategory category,
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ItemIconPickerSheet(
      currentKey: currentKey,
      category: category,
    ),
  );
}

class _ItemIconPickerSheet extends StatefulWidget {
  const _ItemIconPickerSheet({
    required this.currentKey,
    required this.category,
  });

  final String currentKey;
  final ItemCategory category;

  @override
  State<_ItemIconPickerSheet> createState() => _ItemIconPickerSheetState();
}

class _ItemIconPickerSheetState extends State<_ItemIconPickerSheet> {
  static const _curated = <String>[
    'pill', 'apple', 'coffee', 'milk', 'droplet', 'utensils',
    'laptop', 'smartphone', 'headphones', 'camera', 'gamepad', 'monitor',
    'keyboard', 'mouse', 'tablet', 'tv', 'watch', 'batteryCharging',
    'recycle', 'sprayCan', 'showerHead', 'shirt', 'lamp', 'plug',
    'creditCard', 'wallet', 'coins', 'gem', 'cloudUpload', 'music',
    'film', 'video', 'bookOpen', 'rocket', 'sparkles', 'shield',
    'key', 'briefcase', 'globe', 'car', 'plane', 'home',
  ];

  static const _tabs = <String>[
    '常用',
    'Tech',
    'Food',
    'Home',
    'Finance',
    'Work',
    'Fitness',
    'Art',
  ];

  late final TextEditingController _emojiCtrl;
  String _selectedTab = '常用';

  @override
  void initState() {
    super.initState();
    final isCustomEmoji =
        widget.currentKey.isNotEmpty && !HabitIcons.isIcon(widget.currentKey);
    _emojiCtrl = TextEditingController(text: isCustomEmoji ? widget.currentKey : '');
  }

  @override
  void dispose() {
    _emojiCtrl.dispose();
    super.dispose();
  }

  List<String> get _iconsForTab {
    if (_selectedTab == '常用') {
      return _curated.where(HabitIcons.isIcon).toList(growable: false);
    }
    return HabitIcons.categories[_selectedTab] ?? const [];
  }

  String _tabLabel(String key) => switch (key) {
        '常用' => '常用',
        'Tech' => '数码',
        'Food' => '饮食',
        'Home' => '居家',
        'Finance' => '金融',
        'Work' => '办公',
        'Fitness' => '运动',
        'Art' => '影音',
        _ => key,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final icons = _iconsForTab;

    final maxH = (MediaQuery.sizeOf(context).height * 0.7).clamp(280.0, 460.0);

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
              child: Row(
                children: [
                  const Expanded(child: SheetTitle('选择图标')),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(''),
                    child: const Text('恢复默认'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _emojiCtrl,
                      decoration: InputDecoration(
                        labelText: '自定义 Emoji 或单字',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onSubmitted: (v) {
                        final clean = v.trim();
                        if (clean.isNotEmpty) {
                          Navigator.of(context).pop(clean.characters.take(2).toString());
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final clean = _emojiCtrl.text.trim();
                      if (clean.isNotEmpty) {
                        Navigator.of(context).pop(clean.characters.take(2).toString());
                      }
                    },
                    child: const Text('使用'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final tab in _tabs)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          _tabLabel(tab),
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _selectedTab == tab,
                        onSelected: (_) => setState(() => _selectedTab = tab),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: icons.length,
                itemBuilder: (context, index) {
                  final key = icons[index];
                  final selected = widget.currentKey == key;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(key),
                    child: Container(
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.primary.withValues(alpha: 0.16)
                            : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                        border: selected
                            ? Border.all(color: scheme.primary, width: 1.5)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: HabitGlyph(
                        glyph: key,
                        size: 20,
                        color: selected ? scheme.primary : muted,
                      ),
                    ),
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
