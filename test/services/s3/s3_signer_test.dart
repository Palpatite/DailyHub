import 'dart:typed_data';

import 'package:daily_hub/services/s3/s3_config.dart';
import 'package:daily_hub/services/s3/s3_signer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('S3Config validates completeness and normalizes prefix/endpoint', () {
    const empty = S3Config();
    expect(empty.isConfigured, isFalse);

    const cfg = S3Config(
      endpoint: 'https://r2.example.com/',
      region: 'auto',
      bucket: 'my-bucket',
      accessKeyId: 'AKIA123',
      secretAccessKey: 'SECRET456',
      prefix: '/daily_hub',
    );
    expect(cfg.isConfigured, isTrue);
    expect(cfg.normalizedEndpoint, 'https://r2.example.com');
    expect(cfg.normalizedPrefix, 'daily_hub/');
    expect(
      cfg.objectUri('snapshot.json').toString(),
      'https://r2.example.com/my-bucket/daily_hub/snapshot.json',
    );
  });

  test('S3Signer produces deterministic AWS4-HMAC-SHA256 headers', () {
    const cfg = S3Config(
      endpoint: 'https://s3.us-east-1.amazonaws.com',
      region: 'us-east-1',
      bucket: 'test-bucket',
      accessKeyId: 'AKIAEXAMPLE',
      secretAccessKey: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY',
      prefix: 'daily_hub/',
    );
    final uri = cfg.objectUri('snapshot.json');
    final now = DateTime.utc(2026, 12, 26, 1, 2, 3);

    final headers = S3Signer.sign(
      method: 'PUT',
      uri: uri,
      config: cfg,
      payload: Uint8List.fromList([123, 125]), // "{}"
      contentType: 'application/json',
      now: now,
    );

    expect(headers['x-amz-date'], '20261226T010203Z');
    expect(headers['x-amz-content-sha256'], isNotEmpty);
    expect(
      headers['authorization'],
      startsWith('AWS4-HMAC-SHA256 Credential=AKIAEXAMPLE/20261226/us-east-1/s3/aws4_request,'),
    );
    expect(headers['authorization'], contains('Signature='));
  });
}
