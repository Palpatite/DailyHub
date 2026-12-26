import 'dart:convert';

class S3Config {
  const S3Config({
    this.endpoint = '',
    this.bucket = '',
    this.region = 'ap-shanghai',
    this.accessKeyId = '',
    this.secretAccessKey = '',
    this.prefix = 'dailyhub',
    this.pathStyle = false,
    this.syncOnStart = true,
    this.periodicMinutes = 0,
    this.autoSyncOnChange = true,
  });

  final String endpoint;
  final String bucket;
  final String region;
  final String accessKeyId;
  final String secretAccessKey;
  final String prefix;
  final bool pathStyle;
  final bool syncOnStart;
  final int periodicMinutes;
  final bool autoSyncOnChange;

  static String tencentCosEndpoint({
    required String bucket,
    required String region,
  }) {
    final b = bucket.trim();
    final r = region.trim().isEmpty ? 'ap-shanghai' : region.trim();
    return 'https://$b.cos.$r.myqcloud.com';
  }

  bool get isConfigured =>
      endpoint.trim().isNotEmpty &&
      bucket.trim().isNotEmpty &&
      accessKeyId.trim().isNotEmpty &&
      secretAccessKey.trim().isNotEmpty;

  String get normalizedRegion =>
      region.trim().isEmpty ? 'us-east-1' : region.trim();

  String get normalizedPrefix {
    final clean = prefix.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    return clean;
  }

  Uri objectUri(String relativeKey) {
    final cleanKey = relativeKey.trim().replaceAll(RegExp(r'^/+'), '');
    final pref = normalizedPrefix;
    final fullKey = pref.isEmpty ? cleanKey : '$pref/$cleanKey';

    var rawEndpoint = endpoint.trim().replaceAll(RegExp(r'/+$'), '');
    if (!rawEndpoint.startsWith('http://') &&
        !rawEndpoint.startsWith('https://')) {
      rawEndpoint = 'https://$rawEndpoint';
    }
    final base = Uri.parse(rawEndpoint);
    final keySegments = fullKey.split('/').where((s) => s.isNotEmpty).toList();
    final segments = <String>[
      ...base.pathSegments.where((s) => s.isNotEmpty),
      if (pathStyle) bucket.trim(),
      ...keySegments,
    ];
    final encodedPath = '/${segments.map(encodeRfc3986).join('/')}';
    final authority = base.hasPort ? '${base.host}:${base.port}' : base.host;
    return Uri.parse('${base.scheme}://$authority$encodedPath');
  }

  static String encodeRfc3986(String input) {
    final buf = StringBuffer();
    for (final byte in utf8.encode(input)) {
      final isUnreserved = (byte >= 0x41 && byte <= 0x5A) ||
          (byte >= 0x61 && byte <= 0x7A) ||
          (byte >= 0x30 && byte <= 0x39) ||
          byte == 0x2D ||
          byte == 0x2E ||
          byte == 0x5F ||
          byte == 0x7E;
      if (isUnreserved) {
        buf.writeCharCode(byte);
      } else {
        buf.write('%${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      }
    }
    return buf.toString();
  }

  S3Config copyWith({
    String? endpoint,
    String? bucket,
    String? region,
    String? accessKeyId,
    String? secretAccessKey,
    String? prefix,
    bool? pathStyle,
    bool? syncOnStart,
    int? periodicMinutes,
    bool? autoSyncOnChange,
  }) =>
      S3Config(
        endpoint: endpoint ?? this.endpoint,
        bucket: bucket ?? this.bucket,
        region: region ?? this.region,
        accessKeyId: accessKeyId ?? this.accessKeyId,
        secretAccessKey: secretAccessKey ?? this.secretAccessKey,
        prefix: prefix ?? this.prefix,
        pathStyle: pathStyle ?? this.pathStyle,
        syncOnStart: syncOnStart ?? this.syncOnStart,
        periodicMinutes: periodicMinutes ?? this.periodicMinutes,
        autoSyncOnChange: autoSyncOnChange ?? this.autoSyncOnChange,
      );

  Map<String, dynamic> toMap() => {
        'endpoint': endpoint,
        'bucket': bucket,
        'region': region,
        'accessKeyId': accessKeyId,
        'secretAccessKey': secretAccessKey,
        'prefix': prefix,
        'pathStyle': pathStyle,
        'syncOnStart': syncOnStart,
        'periodicMinutes': periodicMinutes,
        'autoSyncOnChange': autoSyncOnChange,
      };

  static S3Config fromMap(Map<String, dynamic> map) => S3Config(
        endpoint: (map['endpoint'] as String?) ?? '',
        bucket: (map['bucket'] as String?) ?? '',
        region: (map['region'] as String?) ?? 'ap-shanghai',
        accessKeyId: (map['accessKeyId'] as String?) ?? '',
        secretAccessKey: (map['secretAccessKey'] as String?) ?? '',
        prefix: (map['prefix'] as String?) ?? 'dailyhub',
        pathStyle: (map['pathStyle'] as bool?) ?? false,
        syncOnStart: (map['syncOnStart'] as bool?) ?? true,
        periodicMinutes: ((map['periodicMinutes'] as num?)?.toInt() ?? 0)
            .clamp(0, 1440),
        autoSyncOnChange: (map['autoSyncOnChange'] as bool?) ?? true,
      );
}
