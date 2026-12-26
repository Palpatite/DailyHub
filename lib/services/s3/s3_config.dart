class S3Config {
  const S3Config({
    this.endpoint = '',
    this.region = 'auto',
    this.bucket = '',
    this.accessKeyId = '',
    this.secretAccessKey = '',
    this.prefix = 'daily_hub/',
    this.autoSyncOnStart = true,
    this.syncIntervalMinutes = 0,
  });

  final String endpoint;
  final String region;
  final String bucket;
  final String accessKeyId;
  final String secretAccessKey;
  final String prefix;
  final bool autoSyncOnStart;
  final int syncIntervalMinutes;

  bool get hasValidEndpoint {
    final uri = Uri.tryParse(normalizedEndpoint);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  bool get isConfigured =>
      hasValidEndpoint &&
      bucket.trim().isNotEmpty &&
      accessKeyId.trim().isNotEmpty &&
      secretAccessKey.trim().isNotEmpty;

  String get normalizedEndpoint {
    var e = endpoint.trim();
    while (e.endsWith('/')) {
      e = e.substring(0, e.length - 1);
    }
    return e;
  }

  String get normalizedRegion =>
      region.trim().isEmpty ? 'auto' : region.trim();

  String get normalizedPrefix {
    var p = prefix.trim();
    while (p.startsWith('/')) {
      p = p.substring(1);
    }
    while (p.endsWith('/')) {
      p = p.substring(0, p.length - 1);
    }
    return p.isEmpty ? '' : '$p/';
  }

  bool get _useVirtualHostedStyle {
    final uri = Uri.tryParse(normalizedEndpoint);
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    return host.contains('aliyuncs.com');
  }

  Uri _baseUri() {
    final uri = Uri.parse(normalizedEndpoint);
    final b = bucket.trim();
    if (_useVirtualHostedStyle && !uri.host.startsWith('$b.')) {
      return uri.replace(host: '$b.${uri.host}');
    }
    return uri;
  }

  static String encodeRfc3986(String input) {
    return Uri.encodeComponent(input)
        .replaceAll('!', '%21')
        .replaceAll("'", '%27')
        .replaceAll('(', '%28')
        .replaceAll(')', '%29')
        .replaceAll('*', '%2A');
  }

  Uri bucketUri() {
    final base = _baseUri();
    if (_useVirtualHostedStyle) {
      return base.replace(path: '/');
    }
    return Uri.parse('$normalizedEndpoint/${encodeRfc3986(bucket.trim())}');
  }

  Uri objectUri(String relativeKey) {
    var cleanKey = relativeKey.trim();
    while (cleanKey.startsWith('/')) {
      cleanKey = cleanKey.substring(1);
    }
    final fullKey = '$normalizedPrefix$cleanKey';
    final encodedSegments = fullKey
        .split('/')
        .where((s) => s.isNotEmpty)
        .map(encodeRfc3986)
        .join('/');
    if (_useVirtualHostedStyle) {
      final base = _baseUri();
      return Uri.parse('${base.scheme}://${base.authority}/$encodedSegments');
    }
    return Uri.parse(
      '$normalizedEndpoint/${encodeRfc3986(bucket.trim())}/$encodedSegments',
    );
  }

  S3Config copyWith({
    String? endpoint,
    String? region,
    String? bucket,
    String? accessKeyId,
    String? secretAccessKey,
    String? prefix,
    bool? autoSyncOnStart,
    int? syncIntervalMinutes,
  }) {
    return S3Config(
      endpoint: endpoint ?? this.endpoint,
      region: region ?? this.region,
      bucket: bucket ?? this.bucket,
      accessKeyId: accessKeyId ?? this.accessKeyId,
      secretAccessKey: secretAccessKey ?? this.secretAccessKey,
      prefix: prefix ?? this.prefix,
      autoSyncOnStart: autoSyncOnStart ?? this.autoSyncOnStart,
      syncIntervalMinutes: syncIntervalMinutes ?? this.syncIntervalMinutes,
    );
  }

  Map<String, dynamic> toMap() => {
        'endpoint': endpoint,
        'region': region,
        'bucket': bucket,
        'accessKeyId': accessKeyId,
        'secretAccessKey': secretAccessKey,
        'prefix': prefix,
        'autoSyncOnStart': autoSyncOnStart,
        'syncIntervalMinutes': syncIntervalMinutes,
      };

  factory S3Config.fromMap(Map<String, dynamic> map) {
    return S3Config(
      endpoint: map['endpoint'] is String ? map['endpoint'] as String : '',
      region: map['region'] is String ? map['region'] as String : 'auto',
      bucket: map['bucket'] is String ? map['bucket'] as String : '',
      accessKeyId:
          map['accessKeyId'] is String ? map['accessKeyId'] as String : '',
      secretAccessKey: map['secretAccessKey'] is String
          ? map['secretAccessKey'] as String
          : '',
      prefix: map['prefix'] is String ? map['prefix'] as String : 'daily_hub/',
      autoSyncOnStart: map['autoSyncOnStart'] != false,
      syncIntervalMinutes:
          map['syncIntervalMinutes'] is num ? (map['syncIntervalMinutes'] as num).toInt() : 0,
    );
  }
}
