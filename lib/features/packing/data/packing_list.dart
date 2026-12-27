class PackingItem {
  const PackingItem({
    required this.id,
    required this.name,
    this.group = '',
    this.quantity = 1,
    this.packed = false,
    this.note = '',
  });

  final String id;
  final String name;
  final String group;
  final int quantity;
  final bool packed;
  final String note;

  PackingItem copyWith({
    String? name,
    String? group,
    int? quantity,
    bool? packed,
    String? note,
  }) =>
      PackingItem(
        id: id,
        name: name ?? this.name,
        group: group ?? this.group,
        quantity: quantity ?? this.quantity,
        packed: packed ?? this.packed,
        note: note ?? this.note,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        if (group.isNotEmpty) 'group': group,
        if (quantity != 1) 'quantity': quantity,
        'packed': packed,
        if (note.isNotEmpty) 'note': note,
      };

  static PackingItem fromMap(Map<String, dynamic> map) => PackingItem(
        id: (map['id'] as String?) ?? '',
        name: (map['name'] as String?) ?? '',
        group: (map['group'] as String?) ?? '',
        quantity: ((map['quantity'] as num?)?.toInt() ?? 1).clamp(1, 999),
        packed: (map['packed'] as bool?) ?? false,
        note: (map['note'] as String?) ?? '',
      );
}

class PackingList {
  const PackingList({
    required this.id,
    required this.title,
    this.items = const [],
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String title;
  final List<PackingItem> items;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
  int get totalCount => items.length;
  int get packedCount => items.where((i) => i.packed).length;
  double get progress => totalCount == 0 ? 0.0 : packedCount / totalCount;
  bool get isAllPacked => totalCount > 0 && packedCount == totalCount;

  PackingList copyWith({
    String? title,
    List<PackingItem>? items,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      PackingList(
        id: id,
        title: title ?? this.title,
        items: items ?? this.items,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'items': [for (final i in items) i.toMap()],
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static PackingList fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];
    final parsedItems = <PackingItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map) {
          try {
            final item = PackingItem.fromMap(Map<String, dynamic>.from(raw));
            if (item.id.isNotEmpty && item.name.trim().isNotEmpty) {
              parsedItems.add(item);
            }
          } catch (_) {}
        }
      }
    }
    final id = (map['id'] as String?)?.trim() ?? '';
    if (id.isEmpty) {
      throw const FormatException('PackingList id cannot be empty');
    }
    return PackingList(
      id: id,
      title: (map['title'] as String?) ?? '',
      items: parsedItems,
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      deletedAt: map['deletedAt'] is String
          ? DateTime.tryParse(map['deletedAt'] as String)
          : null,
    );
  }
}
