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

  bool get isConfigured =>
      normalizedEndpoint.isNotEmpty &&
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

  Uri bucketUri() => Uri.parse('$normalizedEndpoint/${bucket.trim()}');

  Uri objectUri(String relativeKey) {
    var cleanKey = relativeKey.trim();
    while (cleanKey.startsWith('/')) {
      cleanKey = cleanKey.substring(1);
    }
    final fullKey = '$normalizedPrefix$cleanKey';
    final encodedSegments = fullKey
        .split('/')
        .where((s) => s.isNotEmpty)
        .map(Uri.encodeComponent)
        .join('/');
    return Uri.parse(
      '$normalizedEndpoint/${Uri.encodeComponent(bucket.trim())}/$encodedSegments',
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
      endpoint: (map['endpoint'] ?? '') as String,
      region: (map['region'] ?? 'auto') as String,
      bucket: (map['bucket'] ?? '') as String,
      accessKeyId: (map['accessKeyId'] ?? '') as String,
      secretAccessKey: (map['secretAccessKey'] ?? '') as String,
      prefix: (map['prefix'] ?? 'daily_hub/') as String,
      autoSyncOnStart: map['autoSyncOnStart'] != false,
      syncIntervalMinutes: ((map['syncIntervalMinutes'] ?? 0) as num).toInt(),
    );
  }
}
