import 'dart:async';
import 'dart:convert';

import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/services/s3/s3_client.dart';
import 'package:daily_hub/services/s3/s3_config.dart';
import 'package:daily_hub/services/s3/sync_service.dart';
import 'package:material_ui/material_ui.dart';

enum SyncUiState { idle, syncing, success, error }

class SyncController extends ChangeNotifier {
  SyncController({
    S3ObjectStore Function(S3Config config)? storeFactory,
    this.onSynced,
  }) : _storeFactory =
            storeFactory ?? ((cfg) => HttpS3Client(config: cfg)) {
    _load();
    _restartTimer();
  }

  static const _configKey = 's3ConfigJson';
  static const _lastSyncKey = 's3LastSyncAt';

  final S3ObjectStore Function(S3Config config) _storeFactory;
  final Future<void> Function()? onSynced;

  S3Config _config = const S3Config();
  SyncUiState _state = SyncUiState.idle;
  DateTime? _lastSyncAt;
  String? _lastMessage;
  Timer? _periodicTimer;
  bool _disposed = false;

  S3Config get config => _config;
  SyncUiState get state => _state;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastMessage => _lastMessage;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  void _load() {
    final raw = LocalStore.readSetting<String>(_configKey, '');
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _config = S3Config.fromMap(decoded);
        }
      } catch (_) {}
    }
    final lastMs = LocalStore.readSetting<int>(_lastSyncKey, 0);
    if (lastMs > 0) {
      _lastSyncAt = DateTime.fromMillisecondsSinceEpoch(lastMs);
    }
  }

  Future<void> saveConfig(S3Config next) async {
    _config = next;
    await LocalStore.writeSetting(_configKey, jsonEncode(next.toMap()));
    _restartTimer();
    _safeNotify();
  }

  void _restartTimer() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    if (!_config.isConfigured || _config.syncIntervalMinutes <= 0) return;
    _periodicTimer = Timer.periodic(
      Duration(minutes: _config.syncIntervalMinutes),
      (_) => unawaited(syncNow(silent: true)),
    );
  }

  Future<void> runStartupSyncIfEnabled() async {
    if (!_config.isConfigured || !_config.autoSyncOnStart) return;
    await syncNow(silent: true);
  }

  Future<String?> testConnection(S3Config candidate) async {
    if (!candidate.hasValidEndpoint) {
      return 'Endpoint 必须以 http:// 或 https:// 开头';
    }
    if (!candidate.isConfigured) return '请完整填写 Endpoint、Bucket 与密钥';
    final store = _storeFactory(candidate);
    try {
      await store.testConnection();
      return null;
    } catch (e) {
      return '连接失败：$e';
    } finally {
      if (store is HttpS3Client) store.close();
    }
  }

  Future<SyncResult> syncNow({bool silent = false}) async {
    if (!_config.isConfigured) {
      return const SyncResult(succeeded: false, message: '尚未配置 S3 存储');
    }
    if (_state == SyncUiState.syncing) {
      return const SyncResult(succeeded: true, skipped: true, message: '正在同步');
    }

    _state = SyncUiState.syncing;
    if (!silent) _lastMessage = '正在同步…';
    _safeNotify();

    final store = _storeFactory(_config);
    final service = SyncService(store: store);

    try {
      final result = await service.sync();
      if (result.succeeded && !result.skipped) {
        _state = SyncUiState.success;
        _lastSyncAt = DateTime.now();
        _lastMessage = '同步成功';
        await LocalStore.writeSetting(
          _lastSyncKey,
          _lastSyncAt!.millisecondsSinceEpoch,
        );
        await onSynced?.call();
      } else if (result.skipped) {
        _state = SyncUiState.idle;
      } else {
        _state = SyncUiState.error;
        _lastMessage = result.message;
      }
      _safeNotify();
      return result;
    } catch (e) {
      _state = SyncUiState.error;
      _lastMessage = '同步异常：$e';
      _safeNotify();
      return SyncResult(succeeded: false, message: _lastMessage!);
    } finally {
      if (store is HttpS3Client) store.close();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _periodicTimer?.cancel();
    super.dispose();
  }
}
