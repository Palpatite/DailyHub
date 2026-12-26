class WeightEntry {
  const WeightEntry({
    required this.id,
    required this.recordedAt,
    required this.weightKg,
    this.note = '',
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final DateTime recordedAt;
  final double weightKg;
  final String note;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  WeightEntry copyWith({
    DateTime? recordedAt,
    double? weightKg,
    String? note,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      WeightEntry(
        id: id,
        recordedAt: recordedAt ?? this.recordedAt,
        weightKg: weightKg ?? this.weightKg,
        note: note ?? this.note,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'recordedAt': recordedAt.toIso8601String(),
        'weightKg': weightKg,
        'note': note,
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static WeightEntry fromMap(Map<String, dynamic> map) {
    final weight = (map['weightKg'] as num).toDouble();
    if (!weight.isFinite || weight <= 0) {
      throw const FormatException('Invalid weightKg');
    }
    return WeightEntry(
      id: map['id'] as String,
      recordedAt: DateTime.parse(map['recordedAt'] as String),
      weightKg: weight,
      note: (map['note'] as String?) ?? '',
      updatedAt: DateTime.parse(
        (map['updatedAt'] as String?) ?? (map['recordedAt'] as String),
      ),
      deletedAt: map['deletedAt'] is String
          ? DateTime.tryParse(map['deletedAt'] as String)
          : null,
    );
  }
}
