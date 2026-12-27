class BodyFatEntry {
  const BodyFatEntry({
    required this.id,
    required this.recordedAt,
    required this.bodyFatPercent,
    this.note = '',
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final DateTime recordedAt;
  final double bodyFatPercent;
  final String note;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  BodyFatEntry copyWith({
    DateTime? recordedAt,
    double? bodyFatPercent,
    String? note,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      BodyFatEntry(
        id: id,
        recordedAt: recordedAt ?? this.recordedAt,
        bodyFatPercent: bodyFatPercent ?? this.bodyFatPercent,
        note: note ?? this.note,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'recordedAt': recordedAt.toIso8601String(),
        'bodyFatPercent': bodyFatPercent,
        'note': note,
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static BodyFatEntry fromMap(Map<String, dynamic> map) {
    final pct = (map['bodyFatPercent'] as num).toDouble();
    if (!pct.isFinite || pct < 1 || pct > 80) {
      throw const FormatException('Invalid bodyFatPercent');
    }
    return BodyFatEntry(
      id: map['id'] as String,
      recordedAt: DateTime.parse(map['recordedAt'] as String),
      bodyFatPercent: pct,
      note: (map['note'] as String?) ?? '',
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.parse(map['recordedAt'] as String),
      deletedAt: map['deletedAt'] is String
          ? DateTime.tryParse(map['deletedAt'] as String)
          : null,
    );
  }
}
