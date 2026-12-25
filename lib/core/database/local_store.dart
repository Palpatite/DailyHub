import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';

class LocalStore {
  const LocalStore._();

  static const settingsBox = 'settings';
  static const weightsBox = 'weights';
  static const mealsBox = 'meals';
  static const habitsBox = 'habits';

  static const _entityBoxes = [weightsBox, mealsBox, habitsBox];

  static Future<void> init() async {
    await Hive.initFlutter('daily_hub');
    await _openAll();
  }

  static Future<void> initForTest(String path) async {
    Hive.init(path);
    await _openAll();
  }

  static Future<void> _openAll() async {
    await Hive.openBox<dynamic>(settingsBox);
    for (final name in _entityBoxes) {
      await Hive.openBox<String>(name);
    }
  }

  static Future<void> close() async {
    await Hive.close();
  }

  static T readSetting<T>(String key, T fallback) {
    final box = Hive.box<dynamic>(settingsBox);
    final value = box.get(key);
    if (value is T) return value;
    return fallback;
  }

  static Future<void> writeSetting(String key, dynamic value) async {
    final box = Hive.box<dynamic>(settingsBox);
    await box.put(key, value);
  }

  static List<Map<String, dynamic>> readBoxMaps(String boxName) {
    final box = Hive.box<String>(boxName);
    final result = <Map<String, dynamic>>[];
    for (final raw in box.values) {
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
    final box = Hive.box<String>(boxName);
    await box.put(id, jsonEncode(map));
  }
}
