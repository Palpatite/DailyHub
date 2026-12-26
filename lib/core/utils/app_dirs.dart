import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streak/core/database/data_location.dart';

const appDataFolder = 'daily_hub_streak';

bool get isMobile => Platform.isAndroid || Platform.isIOS;

bool get hasAppIcons => isMobile;

bool get hasHomeWidgets =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

bool get hasBiometricLock => !Platform.isLinux;

bool get isFlatpak => Platform.environment.containsKey('FLATPAK_ID');

Future<Directory>? _dataDir;

String _dataPath = '';

String get dataPath => _dataPath;

bool get isPortable =>
    Platform.isWindows &&
    _dataPath.isNotEmpty &&
    _plain(_dataPath) == _plain(DataLocation.portableDir.path);

String _plain(String path) =>
    path.replaceAll(r'\', '/').replaceAll(RegExp(r'/+$'), '').toLowerCase();

Future<Directory> appDataDir() => _dataDir ??= _resolveDataDir().then((dir) {
      _dataPath = dir.path;
      return dir;
    });

@visibleForTesting
void forgetAppDataDir() => _dataDir = null;

Future<Directory> _resolveDataDir() async {
  const wait = Duration(seconds: 15);
  if (isMobile) return getApplicationDocumentsDirectory().timeout(wait);

  final support = await getApplicationSupportDirectory().timeout(wait);
  final isolated = Directory('${support.path}/$appDataFolder');
  final chosen = await DataLocation.resolve(support);
  if (chosen != null) return chosen;
  if (Platform.isLinux || Platform.isMacOS) {
    if (!isolated.existsSync()) isolated.createSync(recursive: true);
    return isolated;
  }

  final fallback = File('${support.path}/.documents-unavailable');
  final used = File('${support.path}/.documents-used');
  if (fallback.existsSync() || DataLocation.holdsData(isolated)) {
    if (!isolated.existsSync()) isolated.createSync(recursive: true);
    return isolated;
  }

  final documents = await _documentsFolder(wait);
  if (documents != null &&
      (used.existsSync() || DataLocation.holdsData(documents))) {
    if (!documents.existsSync()) documents.createSync(recursive: true);
    if (!used.existsSync()) used.createSync(recursive: true);
    return documents;
  }
  if (used.existsSync()) {
    throw FileSystemException(
      'Your DailyHub data lives in Documents\\$appDataFolder, which Windows is not letting the app open right now',
    );
  }
  if (!isolated.existsSync()) isolated.createSync(recursive: true);
  return isolated;
}

Future<Directory?> _documentsFolder(Duration wait) async {
  for (var attempt = 0; attempt < 3; attempt++) {
    try {
      final root = await getApplicationDocumentsDirectory().timeout(wait);
      return Directory('${root.path}/$appDataFolder');
    } catch (error) {
      debugPrint('Documents folder unavailable: $error');
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }
  return null;
}
