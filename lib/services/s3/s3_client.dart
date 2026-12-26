import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:streak/services/s3/s3_config.dart';
import 'package:streak/services/s3/s3_signer.dart';

class S3Object {
  const S3Object({required this.bytes, this.etag});

  final Uint8List bytes;
  final String? etag;
}

abstract interface class S3ObjectStore {
  Future<bool> testConnection();
  Future<bool> headObject(String key);
  Future<S3Object?> getObject(String key);
  Future<Uint8List?> getObjectBytes(String key);
  Future<void> putObjectBytes(
    String key,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
    String? ifMatch,
  });
  void close();
}

class S3Exception implements Exception {
  const S3Exception(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      statusCode == null ? message : 'HTTP $statusCode: $message';
}

class S3PreconditionFailedException extends S3Exception {
  const S3PreconditionFailedException(super.message) : super(statusCode: 412);
}

class S3Client implements S3ObjectStore {
  S3Client(this.config, {http.Client? httpClient})
      : _client = httpClient ?? http.Client(),
        _ownsClient = httpClient == null;

  static const _timeout = Duration(seconds: 25);

  final S3Config config;
  final http.Client _client;
  final bool _ownsClient;

  Map<String, String> _headers(
    String method,
    Uri uri, {
    List<int> payload = const [],
    String? contentType,
    String? ifMatch,
  }) =>
      S3Signer.signHeaders(
        method: method,
        uri: uri,
        region: config.normalizedRegion,
        accessKeyId: config.accessKeyId,
        secretAccessKey: config.secretAccessKey,
        payloadBytes: payload,
        contentType: contentType,
        ifMatch: ifMatch,
      );

  @override
  Future<bool> testConnection() async {
    final uri = config.objectUri('state.json');
    final resp = await _client
        .head(uri, headers: _headers('HEAD', uri))
        .timeout(_timeout);
    if (resp.statusCode == 200 || resp.statusCode == 404) return true;
    throw S3Exception(
      '连接校验失败（请检查 Bucket / Region / SecretId / SecretKey）',
      statusCode: resp.statusCode,
    );
  }

  @override
  Future<bool> headObject(String key) async {
    final uri = config.objectUri(key);
    final resp = await _client
        .head(uri, headers: _headers('HEAD', uri))
        .timeout(_timeout);
    if (resp.statusCode == 200) return true;
    if (resp.statusCode == 404) return false;
    throw S3Exception('HEAD $key 失败', statusCode: resp.statusCode);
  }

  @override
  Future<S3Object?> getObject(String key) async {
    final uri = config.objectUri(key);
    final resp = await _client
        .get(uri, headers: _headers('GET', uri))
        .timeout(_timeout);
    if (resp.statusCode == 200) {
      return S3Object(bytes: resp.bodyBytes, etag: resp.headers['etag']);
    }
    if (resp.statusCode == 404) return null;
    throw S3Exception('下载 $key 失败', statusCode: resp.statusCode);
  }

  @override
  Future<Uint8List?> getObjectBytes(String key) async =>
      (await getObject(key))?.bytes;

  @override
  Future<void> putObjectBytes(
    String key,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
    String? ifMatch,
  }) async {
    final uri = config.objectUri(key);
    final resp = await _client
        .put(
          uri,
          headers: _headers(
            'PUT',
            uri,
            payload: bytes,
            contentType: contentType,
            ifMatch: ifMatch,
          ),
          body: bytes,
        )
        .timeout(_timeout);
    if (resp.statusCode == 412) {
      throw S3PreconditionFailedException('云端 $key 已被其他设备更新');
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw S3Exception('上传 $key 失败', statusCode: resp.statusCode);
    }
  }

  @override
  void close() {
    if (_ownsClient) _client.close();
  }
}
