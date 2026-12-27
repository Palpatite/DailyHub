import 'package:flutter/foundation.dart';
import 'package:streak/app/app_lock.dart';

typedef BiometricVerifier = Future<bool> Function(String reason);

class BiometricGuard {
  const BiometricGuard._();

  static bool _verifying = false;

  @visibleForTesting
  static BiometricVerifier? testOverride;

  /// Verifies device biometric/lockscreen auth when available.
  /// Automatically falls back to `true` on devices without biometric hardware.
  static Future<bool> verify(String reason) async {
    final override = testOverride;
    if (override != null) return override(reason);
    if (_verifying) return false;
    _verifying = true;
    try {
      final available = await AppLockService.isAvailable();
      if (!available) return true;
      return await AppLockService.authenticate(reason);
    } finally {
      _verifying = false;
    }
  }
}
