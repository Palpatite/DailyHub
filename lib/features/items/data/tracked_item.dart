enum ItemCategory {
  medicine,
  electronics;

  String get label => switch (this) {
        ItemCategory.medicine => '药品',
        ItemCategory.electronics => '电子产品',
      };

  static ItemCategory fromName(String? raw) => ItemCategory.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => ItemCategory.medicine,
      );
}

enum ItemUrgency {
  expired,
  expiringSoon,
  safe;

  String get label => switch (this) {
        ItemUrgency.expired => '已过期',
        ItemUrgency.expiringSoon => '临期',
        ItemUrgency.safe => '安全',
      };
}

class TrackedItem {
  const TrackedItem({
    required this.id,
    required this.category,
    required this.name,
    required this.expiryDate,
    this.remindDaysBefore = 30,
    this.note = '',
    this.storageLocation = '',
    this.openedDate,
    this.paoDays,
    this.purchaseDate,
    this.channel = '',
    this.archived = false,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final ItemCategory category;
  final String name;
  final DateTime expiryDate;
  final int remindDaysBefore;
  final String note;
  final String storageLocation;
  final DateTime? openedDate;
  final int? paoDays;
  final DateTime? purchaseDate;
  final String channel;
  final bool archived;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
  bool get isActive => !archived && !isDeleted;

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Effective expiry date: for medicines with both [openedDate] and positive
  /// [paoDays], takes `min(expiryDate, openedDate + paoDays)`.
  DateTime get effectiveExpiryDate {
    final base = _dateOnly(expiryDate);
    if (category == ItemCategory.medicine &&
        openedDate != null &&
        paoDays != null &&
        paoDays! > 0) {
      final paoExpiry = _dateOnly(openedDate!).add(Duration(days: paoDays!));
      return paoExpiry.isBefore(base) ? paoExpiry : base;
    }
    return base;
  }

  int daysRemaining([DateTime? now]) {
    final today = _dateOnly(now ?? DateTime.now());
    return effectiveExpiryDate.difference(today).inDays;
  }

  ItemUrgency urgency([DateTime? now]) {
    final days = daysRemaining(now);
    if (days < 0) return ItemUrgency.expired;
    if (days <= remindDaysBefore) return ItemUrgency.expiringSoon;
    return ItemUrgency.safe;
  }

  DateTime reminderDateTime() {
    final d = effectiveExpiryDate.subtract(Duration(days: remindDaysBefore));
    return DateTime(d.year, d.month, d.day, 9, 0);
  }

  TrackedItem copyWith({
    ItemCategory? category,
    String? name,
    DateTime? expiryDate,
    int? remindDaysBefore,
    String? note,
    String? storageLocation,
    DateTime? openedDate,
    bool clearOpenedDate = false,
    int? paoDays,
    bool clearPaoDays = false,
    DateTime? purchaseDate,
    bool clearPurchaseDate = false,
    String? channel,
    bool? archived,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      TrackedItem(
        id: id,
        category: category ?? this.category,
        name: name ?? this.name,
        expiryDate: expiryDate ?? this.expiryDate,
        remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
        note: note ?? this.note,
        storageLocation: storageLocation ?? this.storageLocation,
        openedDate: clearOpenedDate ? null : (openedDate ?? this.openedDate),
        paoDays: clearPaoDays ? null : (paoDays ?? this.paoDays),
        purchaseDate:
            clearPurchaseDate ? null : (purchaseDate ?? this.purchaseDate),
        channel: channel ?? this.channel,
        archived: archived ?? this.archived,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'category': category.name,
        'name': name,
        'expiryDate': _dateOnly(expiryDate).toIso8601String(),
        'remindDaysBefore': remindDaysBefore,
        'note': note,
        'storageLocation': storageLocation,
        if (openedDate != null)
          'openedDate': _dateOnly(openedDate!).toIso8601String(),
        if (paoDays != null) 'paoDays': paoDays,
        if (purchaseDate != null)
          'purchaseDate': _dateOnly(purchaseDate!).toIso8601String(),
        'channel': channel,
        'archived': archived,
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static TrackedItem fromMap(Map<String, dynamic> map) => TrackedItem(
        id: map['id'] as String,
        category: ItemCategory.fromName(map['category'] as String?),
        name: (map['name'] as String?) ?? '',
        expiryDate: DateTime.parse(map['expiryDate'] as String),
        remindDaysBefore: ((map['remindDaysBefore'] as num?)?.toInt() ?? 30)
            .clamp(0, 3650),
        note: (map['note'] as String?) ?? '',
        storageLocation: (map['storageLocation'] as String?) ?? '',
        openedDate: map['openedDate'] is String
            ? DateTime.tryParse(map['openedDate'] as String)
            : null,
        paoDays: (map['paoDays'] as num?)?.toInt(),
        purchaseDate: map['purchaseDate'] is String
            ? DateTime.tryParse(map['purchaseDate'] as String)
            : null,
        channel: (map['channel'] as String?) ?? '',
        archived: (map['archived'] as bool?) ?? false,
        updatedAt: DateTime.parse(
          (map['updatedAt'] as String?) ?? (map['expiryDate'] as String),
        ),
        deletedAt: map['deletedAt'] is String
            ? DateTime.tryParse(map['deletedAt'] as String)
            : null,
      );
}
