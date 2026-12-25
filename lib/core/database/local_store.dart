import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';

class LocalStore {
  const LocalStore._();

  static const settingsBox = 'settings';
  static const weightsBox = 'weights';
  static const mealsBox = 'meals';
  static const habitsBox = 'habits';
  static const itemsBox = 'items';

  static const _entityBoxes = [weightsBox, mealsBox, habitsBox, itemsBox];

  static bool _inMemory = false;
  static final Map<String, dynamic> _memSettings = {};
  static final Map<String, Map<String, String>> _memBoxes = {};

  static Future<void> init() async {
    _inMemory = false;
    await Hive.initFlutter('daily_hub');
    await _openAll();
  }

  static Future<void> initForTest(String path) async {
    _inMemory = false;
    Hive.init(path);
    await _openAll();
  }

  static void initInMemoryForTest() {
    _inMemory = true;
    _memSettings.clear();
    _memBoxes
      ..clear()
      ..addAll({for (final name in _entityBoxes) name: {}});
  }

  static Future<void> _openAll() async {
    await Hive.openBox<dynamic>(settingsBox);
    for (final name in _entityBoxes) {
      await Hive.openBox<String>(name);
    }
  }

  static Future<void> close() async {
    if (_inMemory) {
      _memSettings.clear();
      _memBoxes.clear();
      _inMemory = false;
      return;
    }
    await Hive.close();
  }

  static T readSetting<T>(String key, T fallback) {
    final value = _inMemory
        ? _memSettings[key]
        : Hive.box<dynamic>(settingsBox).get(key);
    if (value is T) return value;
    return fallback;
  }

  static Future<void> writeSetting(String key, dynamic value) async {
    if (_inMemory) {
      _memSettings[key] = value;
      return;
    }
    await Hive.box<dynamic>(settingsBox).put(key, value);
  }

  static List<Map<String, dynamic>> readBoxMaps(String boxName) {
    final values = _inMemory
        ? (_memBoxes[boxName]?.values ?? const <String>[])
        : Hive.box<String>(boxName).values;
    final result = <Map<String, dynamic>>[];
    for (final raw in values) {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        result.add(decoded);
      }
    }
    return result;
  }

  static Future<void> putBoxMap(
    String boxName,
    String id,
    Map<String, dynamic> map,
  ) async {
    final encoded = jsonEncode(map);
    if (_inMemory) {
      _memBoxes.putIfAbsent(boxName, () => {})[id] = encoded;
      return;
    }
    await Hive.box<String>(boxName).put(id, encoded);
  }
}
