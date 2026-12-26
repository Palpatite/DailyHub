import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:streak/services/s3/s3_config.dart';

class S3Signer {
  const S3Signer._();

  static Map<String, String> signHeaders({
    required String method,
    required Uri uri,
    required String region,
    required String accessKeyId,
    required String secretAccessKey,
    List<int> payloadBytes = const [],
    String? contentType,
    String? ifMatch,
    DateTime? now,
  }) {
    final utc = (now ?? DateTime.now()).toUtc();
    final dateStamp = _formatDate(utc);
    final amzDate = '${dateStamp}T${_formatTime(utc)}Z';
    final payloadHash = sha256.convert(payloadBytes).toString();
    final host = uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;

    final headersToSign = <String, String>{
      'host': host,
      'x-amz-content-sha256': payloadHash,
      'x-amz-date': amzDate,
      if (contentType != null && contentType.isNotEmpty)
        'content-type': contentType,
      if (ifMatch != null && ifMatch.isNotEmpty) 'if-match': ifMatch,
    };

    final sortedKeys = headersToSign.keys.toList()..sort();
    final canonicalHeaders = sortedKeys
        .map((k) => '$k:${headersToSign[k]!.trim()}\n')
        .join();
    final signedHeaders = sortedKeys.join(';');

    final canonicalUri = uri.path.isEmpty ? '/' : uri.path;
    final canonicalQuery = _canonicalQueryString(uri);

    final canonicalRequest = [
      method.toUpperCase(),
      canonicalUri,
      canonicalQuery,
      canonicalHeaders,
      signedHeaders,
      payloadHash,
    ].join('\n');

    final cleanRegion = region.trim().isEmpty ? 'us-east-1' : region.trim();
    final credentialScope = '$dateStamp/$cleanRegion/s3/aws4_request';
    final stringToSign = [
      'AWS4-HMAC-SHA256',
      amzDate,
      credentialScope,
      sha256.convert(utf8.encode(canonicalRequest)).toString(),
    ].join('\n');

    final signingKey = _deriveSigningKey(
      secretAccessKey.trim(),
      dateStamp,
      cleanRegion,
      's3',
    );
    final signature =
        Hmac(sha256, signingKey).convert(utf8.encode(stringToSign)).toString();

    final authorization =
        'AWS4-HMAC-SHA256 Credential=${accessKeyId.trim()}/$credentialScope, '
        'SignedHeaders=$signedHeaders, Signature=$signature';

    return {
      'Authorization': authorization,
      'x-amz-date': amzDate,
      'x-amz-content-sha256': payloadHash,
      if (contentType != null && contentType.isNotEmpty)
        'Content-Type': contentType,
      if (ifMatch != null && ifMatch.isNotEmpty) 'If-Match': ifMatch,
    };
  }

  static List<int> _hmac(List<int> key, String data) =>
      Hmac(sha256, key).convert(utf8.encode(data)).bytes;

  static List<int> _deriveSigningKey(
    String secret,
    String dateStamp,
    String region,
    String service,
  ) {
    final kDate = _hmac(utf8.encode('AWS4$secret'), dateStamp);
    final kRegion = _hmac(kDate, region);
    final kService = _hmac(kRegion, service);
    return _hmac(kService, 'aws4_request');
  }

  static String _canonicalQueryString(Uri uri) {
    if (uri.queryParametersAll.isEmpty) return '';
    final pairs = <String>[];
    final keys = uri.queryParametersAll.keys.toList()..sort();
    for (final k in keys) {
      final values = List<String>.from(uri.queryParametersAll[k]!)..sort();
      for (final v in values) {
        pairs.add('${S3Config.encodeRfc3986(k)}=${S3Config.encodeRfc3986(v)}');
      }
    }
    return pairs.join('&');
  }

  static String _formatDate(DateTime utc) =>
      '${utc.year.toString().padLeft(4, '0')}'
      '${utc.month.toString().padLeft(2, '0')}'
      '${utc.day.toString().padLeft(2, '0')}';

  static String _formatTime(DateTime utc) =>
      '${utc.hour.toString().padLeft(2, '0')}'
      '${utc.minute.toString().padLeft(2, '0')}'
      '${utc.second.toString().padLeft(2, '0')}';
}
