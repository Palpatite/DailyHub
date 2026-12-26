import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/services/s3/s3_config.dart';
import 'package:streak/services/s3/sync_service.dart';

enum SyncStatus { idle, syncing, success, error }

class SyncController extends ChangeNotifier {
  SyncController({
    bool persist = true,
    Duration debounceDuration = const Duration(seconds: 5),
    Future<SyncReport> Function(S3Config config)? syncRunner,
    Future<bool> Function(S3Config config)? connectionTester,
    VoidCallback? onAfterSync,
  })  : _persist = persist,
        _debounceDuration = debounceDuration,
        _service = SyncService(),
        _syncRunner = syncRunner,
        _connectionTester = connectionTester,
        _onAfterSync = onAfterSync {
    if (_persist) {
      _loadFromStore();
    }
    _armPeriodicTimer();
  }

  static const _configKey = 'dailyhubS3Config';
  static const _lastSyncKey = 'dailyhubS3LastSyncAt';

  final bool _persist;
  final Duration _debounceDuration;
  final SyncService _service;
  final Future<SyncReport> Function(S3Config config)? _syncRunner;
  final Future<bool> Function(S3Config config)? _connectionTester;
  VoidCallback? _onAfterSync;

  S3Config _config = const S3Config();
  SyncStatus _status = SyncStatus.idle;
  DateTime? _lastSyncAt;
  String? _lastError;
  SyncReport? _lastReport;
  bool _syncing = false;
  bool _pendingFollowUp = false;
  Timer? _debounceTimer;
  Timer? _periodicTimer;

  S3Config get config => _config;
  bool get isConfigured => _config.isConfigured;
  SyncStatus get status => _status;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastError => _lastError;
  SyncReport? get lastReport => _lastReport;

  set onAfterSync(VoidCallback? callback) => _onAfterSync = callback;

  void _loadFromStore() {
    final map = LocalStore.settingMap(_configKey);
    if (map.isNotEmpty) {
      _config = S3Config.fromMap(map);
    }
    final ts = LocalStore.setting(_lastSyncKey, '');
    _lastSyncAt = ts.isEmpty ? null : DateTime.tryParse(ts);
  }

  Future<void> saveConfig(S3Config next) async {
    _config = next;
    _lastError = null;
    if (_persist) {
      await LocalStore.writeSetting(_configKey, next.toMap());
    }
    _armPeriodicTimer();
    notifyListeners();
  }

  Future<void> clearConfig() async {
    _debounceTimer?.cancel();
    _periodicTimer?.cancel();
    _config = const S3Config();
    _status = SyncStatus.idle;
    _lastError = null;
    if (_persist) {
      await LocalStore.writeSetting(_configKey, const <String, dynamic>{});
    }
    notifyListeners();
  }

  Future<bool> testConnection(S3Config candidate) async {
    if (!candidate.isConfigured) return false;
    final tester = _connectionTester ?? _service.testConnection;
    return tester(candidate);
  }

  void syncOnStartIfEnabled() {
    if (_config.isConfigured && _config.syncOnStart) {
      unawaited(syncNow());
    }
  }

  void notifyLocalChange() {
    if (!_config.isConfigured || !_config.autoSyncOnChange) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      _debounceTimer = null;
      unawaited(syncNow());
    });
  }

  void _armPeriodicTimer() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    if (!_config.isConfigured || _config.periodicMinutes <= 0) return;
    _periodicTimer = Timer.periodic(
      Duration(minutes: _config.periodicMinutes),
      (_) => unawaited(syncNow()),
    );
  }

  Future<bool> syncNow() async {
    if (!_config.isConfigured) return false;
    if (_syncing) {
      _pendingFollowUp = true;
      return false;
    }
    _syncing = true;
    _pendingFollowUp = false;
    _status = SyncStatus.syncing;
    _lastError = null;
    notifyListeners();

    var ok = false;
    try {
      final runner = _syncRunner ?? _service.sync;
      final report = await runner(_config);
      _lastReport = report;
      _lastSyncAt = DateTime.now();
      _status = SyncStatus.success;
      if (_persist) {
        await LocalStore.writeSetting(
          _lastSyncKey,
          _lastSyncAt!.toIso8601String(),
        );
      }
      _onAfterSync?.call();
      ok = true;
    } catch (e) {
      _status = SyncStatus.error;
      _lastError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('S3 sync failed: $e');
    } finally {
      _syncing = false;
      notifyListeners();
      if (_pendingFollowUp) {
        _pendingFollowUp = false;
        unawaited(syncNow());
      }
    }
    return ok;
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _periodicTimer?.cancel();
    super.dispose();
  }
}
