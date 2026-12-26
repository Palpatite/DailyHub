import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/services/s3/s3_client.dart';
import 'package:daily_hub/services/s3/sync_merger.dart';
import 'package:path_provider/path_provider.dart';

class SyncResult {
  const SyncResult({
    required this.succeeded,
    this.skipped = false,
    this.message = '',
  });

  final bool succeeded;
  final bool skipped;
  final String message;
}

class SyncService {
  SyncService({
    required this.store,
    this.mediaCacheDir,
  });

  static const snapshotKey = 'snapshot.json';

  final S3ObjectStore store;
  final String? mediaCacheDir;
  bool _inFlight = false;

  Future<SyncResult> sync() async {
    if (_inFlight) {
      return const SyncResult(
        succeeded: true,
        skipped: true,
        message: '同步正在进行中',
      );
    }
    _inFlight = true;
    try {
      final local = _exportLocalSnapshot();
      final remoteBytes = await store.getObject(snapshotKey);
      final remote = _decodeSnapshot(remoteBytes);

      final merged = SyncMerger.mergeSnapshots(local, remote);
      await _syncMealMedia(merged['meals'] as List<Map<String, dynamic>>);
      await _writeMergedToLocal(merged);

      final sanitizedForUpload = _stripLocalOnlyFields(merged);
      final encoded = Uint8List.fromList(
        utf8.encode(jsonEncode(sanitizedForUpload)),
      );
      await store.putObject(
        snapshotKey,
        encoded,
        contentType: 'application/json',
      );

      return const SyncResult(succeeded: true, message: '同步完成');
    } catch (e) {
      return SyncResult(succeeded: false, message: '同步失败：$e');
    } finally {
      _inFlight = false;
    }
  }

  Map<String, dynamic> _exportLocalSnapshot() => {
        'version': 1,
        'weights': LocalStore.readBoxMaps(LocalStore.weightsBox),
        'meals': LocalStore.readBoxMaps(LocalStore.mealsBox),
        'habits': LocalStore.readBoxMaps(LocalStore.habitsBox),
        'items': LocalStore.readBoxMaps(LocalStore.itemsBox),
      };

  Map<String, dynamic> _decodeSnapshot(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) {
      return {
        'version': 1,
        'weights': const <Map<String, dynamic>>[],
        'meals': const <Map<String, dynamic>>[],
        'habits': const <Map<String, dynamic>>[],
        'items': const <Map<String, dynamic>>[],
      };
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is Map<String, dynamic>) return decoded;
    return const {};
  }

  Future<String> _resolveMediaDir() async {
    if (mediaCacheDir != null) {
      final dir = Directory(mediaCacheDir!);
      if (!dir.existsSync()) await dir.create(recursive: true);
      return dir.path;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}daily_hub_media');
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir.path;
  }

  Future<void> _syncMealMedia(List<Map<String, dynamic>> meals) async {
    String? cachedMediaDir;

    for (final meal in meals) {
      if (meal['deletedAt'] != null) continue;
      final id = meal['id'] as String?;
      if (id == null) continue;

      final localPath = meal['imageLocalPath'] as String?;
      final remoteKey = meal['imageRemoteKey'] as String?;

      // Upload local image if not yet uploaded
      if (localPath != null &&
          localPath.isNotEmpty &&
          (remoteKey == null || remoteKey.isEmpty)) {
        final file = File(localPath);
        if (file.existsSync()) {
          final ext = localPath.contains('.')
              ? localPath.split('.').last.toLowerCase()
              : 'jpg';
          final targetKey = 'media/$id.$ext';
          final bytes = await file.readAsBytes();
          await store.putObject(
            targetKey,
            bytes,
            contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
          );
          meal['imageRemoteKey'] = targetKey;
        }
      } else if (remoteKey != null &&
          remoteKey.isNotEmpty &&
          (localPath == null || !File(localPath).existsSync())) {
        // Download missing remote image locally
        try {
          final bytes = await store.getObject(remoteKey);
          if (bytes != null && bytes.isNotEmpty) {
            cachedMediaDir ??= await _resolveMediaDir();
            final ext = remoteKey.contains('.')
                ? remoteKey.split('.').last.toLowerCase()
                : 'jpg';
            final outPath =
                '$cachedMediaDir${Platform.pathSeparator}sync_$id.$ext';
            await File(outPath).writeAsBytes(bytes);
            meal['imageLocalPath'] = outPath;
          }
        } catch (_) {
          // Best-effort media download; never fail structured data sync
        }
      }
    }
  }

  Future<void> _writeMergedToLocal(Map<String, dynamic> merged) async {
    Future<void> writeBox(String boxName, String key) async {
      final list = merged[key] as List<Map<String, dynamic>>? ?? const [];
      for (final item in list) {
        final id = item['id'] as String?;
        if (id != null) {
          await LocalStore.putBoxMap(boxName, id, item);
        }
      }
    }

    await writeBox(LocalStore.weightsBox, 'weights');
    await writeBox(LocalStore.mealsBox, 'meals');
    await writeBox(LocalStore.habitsBox, 'habits');
    await writeBox(LocalStore.itemsBox, 'items');
  }

  Map<String, dynamic> _stripLocalOnlyFields(Map<String, dynamic> merged) {
    final meals = merged['meals'] as List<Map<String, dynamic>>? ?? const [];
    return {
      'version': 1,
      'weights': merged['weights'],
      'meals': [
        for (final m in meals)
          Map<String, dynamic>.from(m)..remove('imageLocalPath'),
      ],
      'habits': merged['habits'],
      'items': merged['items'],
    };
  }
}
