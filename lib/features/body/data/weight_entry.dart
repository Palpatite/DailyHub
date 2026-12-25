class WeightEntry {
  const WeightEntry({
    required this.id,
    required this.recordedAt,
    required this.weightKg,
    this.note,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final DateTime recordedAt;
  final double weightKg;
  final String? note;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  WeightEntry copyWith({
    DateTime? recordedAt,
    double? weightKg,
    String? note,
    bool clearNote = false,
    int? updatedAt,
    int? deletedAt,
  }) {
    return WeightEntry(
      id: id,
      recordedAt: recordedAt ?? this.recordedAt,
      weightKg: weightKg ?? this.weightKg,
      note: clearNote ? null : (note ?? this.note),
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'recordedAt': recordedAt.toUtc().millisecondsSinceEpoch,
        'weightKg': weightKg,
        'note': note,
        'updatedAt': updatedAt,
        'deletedAt': deletedAt,
      };

  factory WeightEntry.fromMap(Map<String, dynamic> map) {
    return WeightEntry(
      id: map['id'] as String,
      recordedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['recordedAt'] as num).toInt(),
        isUtc: true,
      ).toLocal(),
      weightKg: (map['weightKg'] as num).toDouble(),
      note: map['note'] as String?,
      updatedAt: (map['updatedAt'] as num).toInt(),
      deletedAt: (map['deletedAt'] as num?)?.toInt(),
    );
  }
}
