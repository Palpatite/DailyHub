enum MealType {
  breakfast,
  lunch,
  dinner,
  snack;

  String get label => switch (this) {
        MealType.breakfast => '早餐',
        MealType.lunch => '午餐',
        MealType.dinner => '晚餐',
        MealType.snack => '加餐',
      };

  static MealType fromName(String? raw) => MealType.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => MealType.lunch,
      );
}

class MealEntry {
  const MealEntry({
    required this.id,
    required this.eatenAt,
    required this.mealType,
    required this.description,
    this.calories,
    this.photoPath = '',
    this.photoHash = '',
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final DateTime eatenAt;
  final MealType mealType;
  final String description;
  final int? calories;
  final String photoPath;
  final String photoHash;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  DateTime get day => DateTime(eatenAt.year, eatenAt.month, eatenAt.day);

  MealEntry copyWith({
    DateTime? eatenAt,
    MealType? mealType,
    String? description,
    int? calories,
    bool clearCalories = false,
    String? photoPath,
    String? photoHash,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      MealEntry(
        id: id,
        eatenAt: eatenAt ?? this.eatenAt,
        mealType: mealType ?? this.mealType,
        description: description ?? this.description,
        calories: clearCalories ? null : (calories ?? this.calories),
        photoPath: photoPath ?? this.photoPath,
        photoHash: photoHash ?? this.photoHash,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'eatenAt': eatenAt.toIso8601String(),
        'mealType': mealType.name,
        'description': description,
        if (calories != null) 'calories': calories,
        'photoPath': photoPath,
        if (photoHash.isNotEmpty) 'photoHash': photoHash,
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static MealEntry fromMap(Map<String, dynamic> map) {
    final rawCal = (map['calories'] as num?)?.toInt();
    return MealEntry(
      id: map['id'] as String,
      eatenAt: DateTime.parse(map['eatenAt'] as String),
      mealType: MealType.fromName(map['mealType'] as String?),
      description: (map['description'] as String?) ?? '',
      calories: rawCal != null && rawCal > 0 ? rawCal : null,
      photoPath: (map['photoPath'] as String?) ?? '',
      photoHash: (map['photoHash'] as String?) ?? '',
      updatedAt: DateTime.parse(
        (map['updatedAt'] as String?) ?? (map['eatenAt'] as String),
      ),
      deletedAt: map['deletedAt'] is String
          ? DateTime.tryParse(map['deletedAt'] as String)
          : null,
    );
  }
}
