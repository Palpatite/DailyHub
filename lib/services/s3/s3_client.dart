import 'dart:typed_data';

import 'package:daily_hub/services/s3/s3_config.dart';
import 'package:daily_hub/services/s3/s3_signer.dart';
import 'package:http/http.dart' as http;

abstract interface class S3ObjectStore {
  Future<void> testConnection();
  Future<Uint8List?> getObject(String relativeKey);
  Future<void> putObject(
    String relativeKey,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
  });
}

class S3RequestException implements Exception {
  const S3RequestException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'S3RequestException($statusCode): $message';
}

class HttpS3Client implements S3ObjectStore {
  HttpS3Client({required this.config, http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final S3Config config;
  final http.Client _client;
  final bool _ownsClient;

  static const _timeout = Duration(seconds: 20);

  static String _shortDetail(String body) {
    final cleaned = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return '';
    return cleaned.length > 120 ? '${cleaned.substring(0, 120)}…' : cleaned;
  }

  @override
  Future<void> testConnection() async {
    // Prefer HEAD on snapshot key (works even on prefix-scoped tokens without ListBucket)
    final uri = config.objectUri('snapshot.json');
    final headers = S3Signer.sign(method: 'HEAD', uri: uri, config: config);
    final resp = await _client.head(uri, headers: headers).timeout(_timeout);
    if ((resp.statusCode >= 200 && resp.statusCode < 300) ||
        resp.statusCode == 404) {
      return;
    }
    final detail = _shortDetail(resp.body);
    throw S3RequestException(
      resp.statusCode,
      detail.isEmpty ? '无法连接 S3 存储桶' : '无法连接 S3：$detail',
    );
  }

  @override
  Future<Uint8List?> getObject(String relativeKey) async {
    final uri = config.objectUri(relativeKey);
    final headers = S3Signer.sign(method: 'GET', uri: uri, config: config);
    final resp = await _client.get(uri, headers: headers).timeout(_timeout);
    if (resp.statusCode == 404) return null;
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return resp.bodyBytes;
    }
    final detail = _shortDetail(resp.body);
    throw S3RequestException(
      resp.statusCode,
      detail.isEmpty ? '拉取 $relativeKey 失败' : '拉取失败：$detail',
    );
  }

  @override
  Future<void> putObject(
    String relativeKey,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
  }) async {
    final uri = config.objectUri(relativeKey);
    final headers = S3Signer.sign(
      method: 'PUT',
      uri: uri,
      config: config,
      payload: bytes,
      contentType: contentType,
    );
    final resp = await _client
        .put(uri, headers: headers, body: bytes)
        .timeout(_timeout);
    if (resp.statusCode >= 200 && resp.statusCode < 300) return;
    final detail = _shortDetail(resp.body);
    throw S3RequestException(
      resp.statusCode,
      detail.isEmpty ? '上传 $relativeKey 失败' : '上传失败：$detail',
    );
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
