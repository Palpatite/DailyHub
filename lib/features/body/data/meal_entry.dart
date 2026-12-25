enum MealType {
  breakfast('早餐'),
  lunch('午餐'),
  dinner('晚餐'),
  snack('加餐');

  const MealType(this.label);
  final String label;
}

class MealEntry {
  const MealEntry({
    required this.id,
    required this.eatenAt,
    required this.mealType,
    required this.note,
    this.imageLocalPath,
    this.imageRemoteKey,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final DateTime eatenAt;
  final MealType mealType;
  final String note;
  final String? imageLocalPath;
  final String? imageRemoteKey;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  MealEntry copyWith({
    DateTime? eatenAt,
    MealType? mealType,
    String? note,
    String? imageLocalPath,
    bool clearImageLocalPath = false,
    String? imageRemoteKey,
    int? updatedAt,
    int? deletedAt,
  }) {
    return MealEntry(
      id: id,
      eatenAt: eatenAt ?? this.eatenAt,
      mealType: mealType ?? this.mealType,
      note: note ?? this.note,
      imageLocalPath:
          clearImageLocalPath ? null : (imageLocalPath ?? this.imageLocalPath),
      imageRemoteKey: imageRemoteKey ?? this.imageRemoteKey,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'eatenAt': eatenAt.toUtc().millisecondsSinceEpoch,
        'mealType': mealType.name,
        'note': note,
        'imageLocalPath': imageLocalPath,
        'imageRemoteKey': imageRemoteKey,
        'updatedAt': updatedAt,
        'deletedAt': deletedAt,
      };

  factory MealEntry.fromMap(Map<String, dynamic> map) {
    return MealEntry(
      id: map['id'] as String,
      eatenAt: DateTime.fromMillisecondsSinceEpoch(
        (map['eatenAt'] as num).toInt(),
        isUtc: true,
      ).toLocal(),
      mealType: MealType.values.firstWhere(
        (t) => t.name == map['mealType'],
        orElse: () => MealType.snack,
      ),
      note: (map['note'] ?? '') as String,
      imageLocalPath: map['imageLocalPath'] as String?,
      imageRemoteKey: map['imageRemoteKey'] as String?,
      updatedAt: (map['updatedAt'] as num).toInt(),
      deletedAt: (map['deletedAt'] as num?)?.toInt(),
    );
  }
}
