enum PersonalInfoGroup {
  address,
  size,
  custom;

  String get label => switch (this) {
        PersonalInfoGroup.address => '快递地址',
        PersonalInfoGroup.size => '尺码档案',
        PersonalInfoGroup.custom => '常用信息',
      };

  static PersonalInfoGroup fromName(String? raw) =>
      PersonalInfoGroup.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => PersonalInfoGroup.custom,
      );
}

class InfoSpecField {
  const InfoSpecField({required this.label, required this.value});

  final String label;
  final String value;

  Map<String, dynamic> toMap() => {'label': label, 'value': value};

  static InfoSpecField fromMap(Map<String, dynamic> map) => InfoSpecField(
        label: (map['label'] as String?) ?? '',
        value: (map['value'] as String?) ?? '',
      );
}

class PersonalInfoEntry {
  const PersonalInfoEntry({
    required this.id,
    required this.group,
    required this.title,
    this.subTag = '',
    this.recipient = '',
    this.phone = '',
    this.detail = '',
    this.specs = const [],
    this.note = '',
    this.sensitive = false,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final PersonalInfoGroup group;
  final String title;
  final String subTag;
  final String recipient;
  final String phone;
  final String detail;
  final List<InfoSpecField> specs;
  final String note;
  final bool sensitive;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  String get copyText {
    if (group == PersonalInfoGroup.address) {
      return [recipient, phone, detail]
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .join(' ');
    }
    final lines = <String>[
      if (title.trim().isNotEmpty && group == PersonalInfoGroup.size)
        subTag.trim().isNotEmpty ? '${title.trim()}（${subTag.trim()}）' : title.trim(),
      if (detail.trim().isNotEmpty) detail.trim(),
      for (final s in specs)
        if (s.label.trim().isNotEmpty || s.value.trim().isNotEmpty)
          s.label.trim().isEmpty
              ? s.value.trim()
              : '${s.label.trim()}：${s.value.trim()}',
      if (note.trim().isNotEmpty && group != PersonalInfoGroup.custom)
        '备注：${note.trim()}',
    ];
    return lines.join('\n');
  }

  PersonalInfoEntry copyWith({
    PersonalInfoGroup? group,
    String? title,
    String? subTag,
    String? recipient,
    String? phone,
    String? detail,
    List<InfoSpecField>? specs,
    String? note,
    bool? sensitive,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      PersonalInfoEntry(
        id: id,
        group: group ?? this.group,
        title: title ?? this.title,
        subTag: subTag ?? this.subTag,
        recipient: recipient ?? this.recipient,
        phone: phone ?? this.phone,
        detail: detail ?? this.detail,
        specs: specs ?? this.specs,
        note: note ?? this.note,
        sensitive: sensitive ?? this.sensitive,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'group': group.name,
        'title': title,
        'subTag': subTag,
        'recipient': recipient,
        'phone': phone,
        'detail': detail,
        'specs': [for (final s in specs) s.toMap()],
        'note': note,
        'sensitive': sensitive,
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static PersonalInfoEntry fromMap(Map<String, dynamic> map) {
    final rawSpecs = map['specs'];
    final specs = <InfoSpecField>[];
    if (rawSpecs is List) {
      for (final s in rawSpecs) {
        if (s is Map) {
          specs.add(InfoSpecField.fromMap(Map<String, dynamic>.from(s)));
        }
      }
    }
    return PersonalInfoEntry(
      id: map['id'] as String,
      group: PersonalInfoGroup.fromName(map['group'] as String?),
      title: (map['title'] as String?) ?? '',
      subTag: (map['subTag'] as String?) ?? '',
      recipient: (map['recipient'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      detail: (map['detail'] as String?) ?? '',
      specs: specs,
      note: (map['note'] as String?) ?? '',
      sensitive: (map['sensitive'] as bool?) ?? false,
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      deletedAt: map['deletedAt'] is String
          ? DateTime.tryParse(map['deletedAt'] as String)
          : null,
    );
  }
}
