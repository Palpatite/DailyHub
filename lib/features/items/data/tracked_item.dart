enum ItemCategory {
  medicine,
  electronics,
  consumable,
  subscription,
  document;

  String get label => switch (this) {
        ItemCategory.medicine => '药食',
        ItemCategory.electronics => '电子产品',
        ItemCategory.consumable => '耗材换新',
        ItemCategory.subscription => '订阅服务',
        ItemCategory.document => '证件到期',
      };

  String get shortLabel => switch (this) {
        ItemCategory.medicine => '药食',
        ItemCategory.electronics => '电子',
        ItemCategory.consumable => '耗材',
        ItemCategory.subscription => '订阅',
        ItemCategory.document => '证件',
      };

  int get defaultRemindDays => switch (this) {
        ItemCategory.medicine => 30,
        ItemCategory.electronics => 30,
        ItemCategory.consumable => 7,
        ItemCategory.subscription => 7,
        ItemCategory.document => 180,
      };

  static ItemCategory fromName(String? raw) => ItemCategory.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => ItemCategory.medicine,
      );
}

enum SubscriptionBillingMode {
  monthly,
  yearly,
  oneTime;

  String get label => switch (this) {
        SubscriptionBillingMode.monthly => '按月循环',
        SubscriptionBillingMode.yearly => '按年循环',
        SubscriptionBillingMode.oneTime => '用完为止',
      };

  String get shortLabel => switch (this) {
        SubscriptionBillingMode.monthly => '月订',
        SubscriptionBillingMode.yearly => '年订',
        SubscriptionBillingMode.oneTime => '按量',
      };

  static SubscriptionBillingMode fromName(String? raw) =>
      SubscriptionBillingMode.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => SubscriptionBillingMode.monthly,
      );
}

class CurrencyPreset {
  const CurrencyPreset(this.code, this.symbol, this.defaultRateToCny);

  final String code;
  final String symbol;
  final double defaultRateToCny;

  static const all = [
    CurrencyPreset('CNY', '¥', 1.0),
    CurrencyPreset('USD', r'$', 7.25),
    CurrencyPreset('HKD', r'HK$', 0.93),
    CurrencyPreset('EUR', '€', 7.85),
    CurrencyPreset('JPY', 'JP¥', 0.048),
  ];

  static CurrencyPreset of(String code) => all.firstWhere(
        (c) => c.code == code.toUpperCase(),
        orElse: () => all.first,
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
    this.tag = '',
    this.storageLocation = '',
    this.openedDate,
    this.paoDays,
    this.purchaseDate,
    this.channel = '',
    this.cycleDays,
    this.lastRenewedDate,
    this.billingMode = SubscriptionBillingMode.monthly,
    this.billingIntervalMonths = 1,
    this.autoRenew = false,
    this.price,
    this.currency = 'CNY',
    this.exchangeRate = 1.0,
    this.iconKey = '',
    this.colorValue,
    this.photoPath = '',
    this.photoHash = '',
    this.documentNumber = '',
    this.archived = false,
    this.archivedAt,
    this.archiveRetentionDays,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final ItemCategory category;
  final String name;
  final DateTime expiryDate;
  final int remindDaysBefore;
  final String note;
  final String tag;
  final String storageLocation;
  final DateTime? openedDate;
  final int? paoDays;
  final DateTime? purchaseDate;
  final String channel;
  final int? cycleDays;
  final DateTime? lastRenewedDate;
  final SubscriptionBillingMode billingMode;
  final int billingIntervalMonths;
  final bool autoRenew;
  final double? price;
  final String currency;
  final double exchangeRate;
  final String iconKey;
  final int? colorValue;
  final String photoPath;
  final String photoHash;
  final String documentNumber;
  final bool archived;
  final DateTime? archivedAt;
  final int? archiveRetentionDays;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
  bool get isActive => !archived && !isDeleted;
  bool get hasPhoto => photoPath.trim().isNotEmpty;
  bool get hasDocumentNumber =>
      category == ItemCategory.document && documentNumber.trim().isNotEmpty;

  int effectiveRetentionDays(int defaultRetentionDays) =>
      (archiveRetentionDays ?? defaultRetentionDays).clamp(1, 3650);

  int archiveDaysRemaining(int defaultRetentionDays, [DateTime? now]) {
    if (!archived) return 0;
    final ref = _dateOnly(now ?? DateTime.now());
    final base = _dateOnly(archivedAt ?? updatedAt);
    final expiresOn = base.add(Duration(days: effectiveRetentionDays(defaultRetentionDays)));
    return expiresOn.difference(ref).inDays;
  }

  bool isArchiveExpired(int defaultRetentionDays, [DateTime? now]) =>
      archived && archiveDaysRemaining(defaultRetentionDays, now) < 0;

  double? get effectivePriceCny {
    final p = price;
    if (p == null || !p.isFinite || p <= 0) return null;
    final rate = exchangeRate.isFinite && exchangeRate > 0 ? exchangeRate : 1.0;
    final result = p * rate;
    return result.isFinite ? result : null;
  }

  double? get monthlyEquivalentCny {
    if (category != ItemCategory.subscription) return null;
    final cny = effectivePriceCny;
    if (cny == null) return null;
    return switch (billingMode) {
      SubscriptionBillingMode.monthly =>
        cny / (billingIntervalMonths <= 0 ? 1 : billingIntervalMonths),
      SubscriptionBillingMode.yearly => cny / 12.0,
      SubscriptionBillingMode.oneTime => null,
    };
  }

  bool get canRenew => switch (category) {
        ItemCategory.consumable => (cycleDays ?? 0) > 0,
        ItemCategory.subscription =>
          billingMode != SubscriptionBillingMode.oneTime,
        _ => false,
      };

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static DateTime addMonthsClamped(DateTime date, int months) {
    final totalMonths = date.year * 12 + (date.month - 1) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = totalMonths % 12 + 1;
    final maxDay = DateTime(targetYear, targetMonth + 1, 0).day;
    final targetDay = date.day > maxDay ? maxDay : date.day;
    return DateTime(targetYear, targetMonth, targetDay);
  }

  DateTime nextExpiryAfterRenew([DateTime? at]) {
    final today = _dateOnly(at ?? DateTime.now());
    if (category == ItemCategory.consumable) {
      final days = (cycleDays ?? 90).clamp(1, 3650);
      return today.add(Duration(days: days));
    }
    if (category == ItemCategory.subscription) {
      final current = _dateOnly(expiryDate);
      final base = current.isAfter(today) ? current : today;
      return switch (billingMode) {
        SubscriptionBillingMode.monthly =>
          addMonthsClamped(base, billingIntervalMonths.clamp(1, 120)),
        SubscriptionBillingMode.yearly => addMonthsClamped(base, 12),
        SubscriptionBillingMode.oneTime => current,
      };
    }
    return _dateOnly(expiryDate);
  }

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
    String? tag,
    String? storageLocation,
    DateTime? openedDate,
    bool clearOpenedDate = false,
    int? paoDays,
    bool clearPaoDays = false,
    DateTime? purchaseDate,
    bool clearPurchaseDate = false,
    String? channel,
    int? cycleDays,
    bool clearCycleDays = false,
    DateTime? lastRenewedDate,
    bool clearLastRenewedDate = false,
    SubscriptionBillingMode? billingMode,
    int? billingIntervalMonths,
    bool? autoRenew,
    double? price,
    bool clearPrice = false,
    String? currency,
    double? exchangeRate,
    String? iconKey,
    int? colorValue,
    bool clearColorValue = false,
    String? photoPath,
    String? photoHash,
    String? documentNumber,
    bool? archived,
    DateTime? archivedAt,
    bool clearArchivedAt = false,
    int? archiveRetentionDays,
    bool clearArchiveRetentionDays = false,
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
        tag: tag ?? this.tag,
        storageLocation: storageLocation ?? this.storageLocation,
        openedDate: clearOpenedDate ? null : (openedDate ?? this.openedDate),
        paoDays: clearPaoDays ? null : (paoDays ?? this.paoDays),
        purchaseDate:
            clearPurchaseDate ? null : (purchaseDate ?? this.purchaseDate),
        channel: channel ?? this.channel,
        cycleDays: clearCycleDays ? null : (cycleDays ?? this.cycleDays),
        lastRenewedDate: clearLastRenewedDate
            ? null
            : (lastRenewedDate ?? this.lastRenewedDate),
        billingMode: billingMode ?? this.billingMode,
        billingIntervalMonths:
            billingIntervalMonths ?? this.billingIntervalMonths,
        autoRenew: autoRenew ?? this.autoRenew,
        price: clearPrice ? null : (price ?? this.price),
        currency: currency ?? this.currency,
        exchangeRate: exchangeRate ?? this.exchangeRate,
        iconKey: iconKey ?? this.iconKey,
        colorValue: clearColorValue ? null : (colorValue ?? this.colorValue),
        photoPath: photoPath ?? this.photoPath,
        photoHash: photoHash ?? this.photoHash,
        documentNumber: documentNumber ?? this.documentNumber,
        archived: archived ?? this.archived,
        archivedAt: clearArchivedAt ? null : (archivedAt ?? this.archivedAt),
        archiveRetentionDays: clearArchiveRetentionDays
            ? null
            : (archiveRetentionDays ?? this.archiveRetentionDays),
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
        if (tag.isNotEmpty) 'tag': tag,
        'storageLocation': storageLocation,
        if (openedDate != null)
          'openedDate': _dateOnly(openedDate!).toIso8601String(),
        if (paoDays != null) 'paoDays': paoDays,
        if (purchaseDate != null)
          'purchaseDate': _dateOnly(purchaseDate!).toIso8601String(),
        'channel': channel,
        if (cycleDays != null) 'cycleDays': cycleDays,
        if (lastRenewedDate != null)
          'lastRenewedDate': _dateOnly(lastRenewedDate!).toIso8601String(),
        'billingMode': billingMode.name,
        'billingIntervalMonths': billingIntervalMonths,
        'autoRenew': autoRenew,
        if (price != null) 'price': price,
        'currency': currency,
        'exchangeRate': exchangeRate,
        if (iconKey.isNotEmpty) 'iconKey': iconKey,
        if (colorValue != null) 'colorValue': colorValue,
        if (photoPath.isNotEmpty) 'photoPath': photoPath,
        if (photoHash.isNotEmpty) 'photoHash': photoHash,
        if (documentNumber.isNotEmpty) 'documentNumber': documentNumber,
        'archived': archived,
        if (archivedAt != null) 'archivedAt': archivedAt!.toIso8601String(),
        if (archiveRetentionDays != null)
          'archiveRetentionDays': archiveRetentionDays,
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
        tag: (map['tag'] as String?) ?? '',
        storageLocation: (map['storageLocation'] as String?) ?? '',
        openedDate: map['openedDate'] is String
            ? DateTime.tryParse(map['openedDate'] as String)
            : null,
        paoDays: (map['paoDays'] as num?)?.toInt(),
        purchaseDate: map['purchaseDate'] is String
            ? DateTime.tryParse(map['purchaseDate'] as String)
            : null,
        channel: (map['channel'] as String?) ?? '',
        cycleDays: (map['cycleDays'] as num?)?.toInt(),
        lastRenewedDate: map['lastRenewedDate'] is String
            ? DateTime.tryParse(map['lastRenewedDate'] as String)
            : null,
        billingMode:
            SubscriptionBillingMode.fromName(map['billingMode'] as String?),
        billingIntervalMonths:
            ((map['billingIntervalMonths'] as num?)?.toInt() ?? 1)
                .clamp(1, 120),
        autoRenew: (map['autoRenew'] as bool?) ?? false,
        price: () {
          final raw = (map['price'] as num?)?.toDouble();
          return raw != null && raw.isFinite && raw > 0 ? raw : null;
        }(),
        currency: (map['currency'] as String?)?.isNotEmpty == true
            ? (map['currency'] as String).toUpperCase()
            : 'CNY',
        exchangeRate: () {
          final raw = (map['exchangeRate'] as num?)?.toDouble();
          if (raw == null || !raw.isFinite || raw <= 0) return 1.0;
          return raw.clamp(0.0001, 100000.0);
        }(),
        iconKey: (map['iconKey'] as String?) ?? '',
        colorValue: (map['colorValue'] as num?)?.toInt(),
        photoPath: (map['photoPath'] as String?) ?? '',
        photoHash: (map['photoHash'] as String?) ?? '',
        documentNumber: (map['documentNumber'] as String?) ?? '',
        archived: (map['archived'] as bool?) ?? false,
        archivedAt: map['archivedAt'] is String
            ? DateTime.tryParse(map['archivedAt'] as String)
            : null,
        archiveRetentionDays: (map['archiveRetentionDays'] as num?)?.toInt(),
        updatedAt: DateTime.parse(
          (map['updatedAt'] as String?) ?? (map['expiryDate'] as String),
        ),
        deletedAt: map['deletedAt'] is String
            ? DateTime.tryParse(map['deletedAt'] as String)
            : null,
      );
}
