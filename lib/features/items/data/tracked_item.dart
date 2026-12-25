enum ItemCategory {
  electronics('电子过保'),
  medicine('药品临期');

  const ItemCategory(this.label);
  final String label;
}

enum ExpiryStatus { expired, expiringSoon, safe }

class TrackedItem {
  const TrackedItem({
    required this.id,
    required this.name,
    required this.category,
    this.startDate,
    required this.expiryDate,
    this.remindDaysBefore = 30,
    this.note,
    this.archived = false,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final ItemCategory category;
  final DateTime? startDate;
  final DateTime expiryDate;
  final int remindDaysBefore;
  final String? note;
  final bool archived;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  DateTime get _expiryDay =>
      DateTime(expiryDate.year, expiryDate.month, expiryDate.day);

  DateTime get remindDate => DateTime(
        expiryDate.year,
        expiryDate.month,
        expiryDate.day - remindDaysBefore,
        9,
        0,
      );

  int daysRemaining({DateTime? today}) {
    final now = today ?? DateTime.now();
    final todayDay = DateTime(now.year, now.month, now.day);
    return _expiryDay.difference(todayDay).inDays;
  }

  ExpiryStatus status({DateTime? today}) {
    final days = daysRemaining(today: today);
    if (days < 0) return ExpiryStatus.expired;
    if (days <= remindDaysBefore) return ExpiryStatus.expiringSoon;
    return ExpiryStatus.safe;
  }

  TrackedItem copyWith({
    String? name,
    ItemCategory? category,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? expiryDate,
    int? remindDaysBefore,
    String? note,
    bool clearNote = false,
    bool? archived,
    int? updatedAt,
    int? deletedAt,
  }) {
    return TrackedItem(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      expiryDate: expiryDate ?? this.expiryDate,
      remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
      note: clearNote ? null : (note ?? this.note),
      archived: archived ?? this.archived,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category.name,
        'startDate': startDate?.toUtc().millisecondsSinceEpoch,
        'expiryDate': expiryDate.toUtc().millisecondsSinceEpoch,
        'remindDaysBefore': remindDaysBefore,
        'note': note,
        'archived': archived,
        'updatedAt': updatedAt,
        'deletedAt': deletedAt,
      };

  factory TrackedItem.fromMap(Map<String, dynamic> map) {
    final rawStart = (map['startDate'] as num?)?.toInt();
    return TrackedItem(
      id: map['id'] as String,
      name: (map['name'] ?? '') as String,
      category: ItemCategory.values.firstWhere(
        (c) => c.name == map['category'],
        orElse: () => ItemCategory.electronics,
      ),
      startDate: rawStart == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(rawStart, isUtc: true).toLocal(),
      expiryDate: DateTime.fromMillisecondsSinceEpoch(
        (map['expiryDate'] as num).toInt(),
        isUtc: true,
      ).toLocal(),
      remindDaysBefore: ((map['remindDaysBefore'] ?? 30) as num).toInt(),
      note: map['note'] as String?,
      archived: map['archived'] == true,
      updatedAt: (map['updatedAt'] as num).toInt(),
      deletedAt: (map['deletedAt'] as num?)?.toInt(),
    );
  }
}
