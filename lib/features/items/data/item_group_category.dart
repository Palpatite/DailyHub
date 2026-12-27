import 'package:flutter/material.dart';
import 'package:streak/features/items/data/tracked_item.dart';

class ItemGroupCategory {
  const ItemGroupCategory({
    required this.id,
    required this.scope,
    required this.name,
    required this.colorValue,
    this.icon = 'folder',
    this.order = 0,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final ItemCategory scope;
  final String name;
  final int colorValue;
  final String icon;
  final int order;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Color get color => Color(colorValue);
  bool get isDeleted => deletedAt != null;

  ItemGroupCategory copyWith({
    ItemCategory? scope,
    String? name,
    int? colorValue,
    String? icon,
    int? order,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      ItemGroupCategory(
        id: id,
        scope: scope ?? this.scope,
        name: name ?? this.name,
        colorValue: colorValue ?? this.colorValue,
        icon: icon ?? this.icon,
        order: order ?? this.order,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'scope': scope.name,
        'name': name,
        'colorValue': colorValue,
        'icon': icon,
        'order': order,
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static ItemGroupCategory fromMap(Map<String, dynamic> map) {
    final id = (map['id'] as String?)?.trim() ?? '';
    final name = (map['name'] as String?)?.trim() ?? '';
    if (id.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid ItemGroupCategory');
    }
    return ItemGroupCategory(
      id: id,
      scope: ItemCategory.fromName(map['scope'] as String?),
      name: name,
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFF7C3AED,
      icon: (map['icon'] as String?)?.isNotEmpty == true
          ? map['icon'] as String
          : 'folder',
      order: (map['order'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      deletedAt: map['deletedAt'] is String
          ? DateTime.tryParse(map['deletedAt'] as String)
          : null,
    );
  }

  static const palette = <int>[
    0xFF7C3AED,
    0xFF0EA5E9,
    0xFF10B981,
    0xFFF59E0B,
    0xFFEF4444,
    0xFFEC4899,
    0xFF6366F1,
    0xFF14B8A6,
  ];

  static int colorForName(String name) =>
      palette[name.hashCode.abs() % palette.length];

  static String defaultIconFor(ItemCategory scope) => switch (scope) {
        ItemCategory.medicine => 'pill',
        ItemCategory.electronics => 'laptop',
        ItemCategory.consumable => 'shopping',
        ItemCategory.subscription => 'wallet',
        ItemCategory.document => 'bookmark',
      };

  static List<({String name, String icon, int color})> suggestionsFor(
    ItemCategory scope,
  ) =>
      switch (scope) {
        ItemCategory.medicine => const [
            (name: '常备药', icon: 'pill', color: 0xFFEF4444),
            (name: '保健品', icon: 'heart', color: 0xFF10B981),
            (name: '零食', icon: 'apple', color: 0xFFF59E0B),
            (name: '饮品', icon: 'coffee', color: 0xFF0EA5E9),
          ],
        ItemCategory.electronics => const [
            (name: '办公', icon: 'laptop', color: 0xFF6366F1),
            (name: '影音', icon: 'camera', color: 0xFFEC4899),
            (name: '数码配件', icon: 'phone', color: 0xFF0EA5E9),
          ],
        ItemCategory.consumable => const [
            (name: '个护', icon: 'droplet', color: 0xFF0EA5E9),
            (name: '家电', icon: 'home', color: 0xFF7C3AED),
            (name: '日用', icon: 'shopping', color: 0xFF10B981),
          ],
        ItemCategory.subscription => const [
            (name: 'AI', icon: 'sparkles', color: 0xFF7C3AED),
            (name: '影音', icon: 'music', color: 0xFFEC4899),
            (name: '云服务', icon: 'globe', color: 0xFF0EA5E9),
            (name: '效率', icon: 'bolt', color: 0xFFF59E0B),
          ],
        ItemCategory.document => const [
            (name: '身份', icon: 'bookmark', color: 0xFF6366F1),
            (name: '出行', icon: 'plane', color: 0xFF0EA5E9),
            (name: '驾照', icon: 'car', color: 0xFF10B981),
          ],
      };
}
