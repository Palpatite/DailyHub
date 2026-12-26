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
      final remoteBytes = await store.getObject(snapshotKey);
      final remote = _decodeSnapshot(remoteBytes);

      // Merge against current local state and sync meal media
      final initialMerged = SyncMerger.mergeSnapshots(
        _exportLocalSnapshot(),
        remote,
      );
      await _syncMealMedia(initialMerged['meals'] as List<Map<String, dynamic>>);

      // Re-merge against latest local Hive state to preserve concurrent edits made during network awaits
      final finalMerged = SyncMerger.mergeSnapshots(
        _exportLocalSnapshot(),
        initialMerged,
      );
      await _writeMergedToLocal(finalMerged);

      final sanitizedForUpload = _stripLocalOnlyFields(finalMerged);
      final nextJson = jsonEncode(sanitizedForUpload);
      final remoteCanonical = remoteBytes == null
          ? null
          : jsonEncode(_stripLocalOnlyFields(SyncMerger.mergeSnapshots(
              const {
                'weights': <Map<String, dynamic>>[],
                'meals': <Map<String, dynamic>>[],
                'habits': <Map<String, dynamic>>[],
                'items': <Map<String, dynamic>>[],
              },
              remote,
            )));

      if (remoteCanonical == null || nextJson != remoteCanonical) {
        final encoded = Uint8List.fromList(utf8.encode(nextJson));
        await store.putObject(
          snapshotKey,
          encoded,
          contentType: 'application/json',
        );
      }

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
    if (bytes == null) {
      return {
        'version': 1,
        'weights': const <Map<String, dynamic>>[],
        'meals': const <Map<String, dynamic>>[],
        'habits': const <Map<String, dynamic>>[],
        'items': const <Map<String, dynamic>>[],
      };
    }
    if (bytes.isEmpty) {
      throw const FormatException('远端快照为空，已中止以防覆盖数据');
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('远端快照格式异常，已中止同步');
    }
    final version = decoded['version'];
    if (version != null && version != 1) {
      throw FormatException('不支持的远端快照版本：$version');
    }
    for (final key in const ['weights', 'meals', 'habits', 'items']) {
      final v = decoded[key];
      if (v != null && v is! List) {
        throw FormatException('远端快照字段 $key 格式异常');
      }
    }
    return decoded;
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

  static String _safeBasenameExt(String pathOrKey) {
    final base = pathOrKey.split(RegExp(r'[/\\]')).last;
    final dot = base.lastIndexOf('.');
    if (dot <= 0 || dot == base.length - 1) return 'jpg';
    final raw = base.substring(dot + 1).toLowerCase();
    final clean = raw.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return clean.isEmpty ? 'jpg' : clean;
  }

  static String _safeId(String id) =>
      id.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');

  static String _imageContentType(String ext) => switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };

  Future<void> _syncMealMedia(List<Map<String, dynamic>> meals) async {
    String? cachedMediaDir;

    for (final meal in meals) {
      if (meal['deletedAt'] != null) continue;
      final id = meal['id'] as String?;
      if (id == null) continue;
      final safeId = _safeId(id);

      final localPath = meal['imageLocalPath'] is String
          ? meal['imageLocalPath'] as String
          : null;
      final remoteKey = meal['imageRemoteKey'] is String
          ? meal['imageRemoteKey'] as String
          : null;

      if (localPath != null &&
          localPath.isNotEmpty &&
          (remoteKey == null || remoteKey.isEmpty)) {
        try {
          final file = File(localPath);
          if (file.existsSync()) {
            final ext = _safeBasenameExt(localPath);
            final targetKey = 'media/$safeId.$ext';
            final bytes = await file.readAsBytes();
            await store.putObject(
              targetKey,
              bytes,
              contentType: _imageContentType(ext),
            );
            meal['imageRemoteKey'] = targetKey;
          }
        } catch (_) {
          // Best-effort media upload; never abort structured data sync
        }
      } else if (remoteKey != null &&
          remoteKey.isNotEmpty &&
          (localPath == null || !File(localPath).existsSync())) {
        try {
          final bytes = await store.getObject(remoteKey);
          if (bytes != null && bytes.isNotEmpty) {
            cachedMediaDir ??= await _resolveMediaDir();
            final ext = _safeBasenameExt(remoteKey);
            final outPath =
                '$cachedMediaDir${Platform.pathSeparator}sync_$safeId.$ext';
            await File(outPath).writeAsBytes(bytes);
            meal['imageLocalPath'] = outPath;
          }
        } catch (_) {
          // Best-effort media download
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
