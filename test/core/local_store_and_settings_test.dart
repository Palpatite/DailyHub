import 'dart:io';

import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/core/models/syncable.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daily_hub_core_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await LocalStore.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('dayKeyOf zero-pads month and day', () {
    expect(dayKeyOf(DateTime(2026, 1, 5)), '2026-01-05');
    expect(dayKeyOf(DateTime(2026, 12, 25)), '2026-12-25');
  });

  test('LocalStore persists map entries across close and reopen', () async {
    await LocalStore.putBoxMap(LocalStore.weightsBox, 'w1', {
      'id': 'w1',
      'weightKg': 68.5,
      'updatedAt': 1700000000000,
    });

    await LocalStore.close();
    await LocalStore.initForTest(tempDir.path);

    final maps = LocalStore.readBoxMaps(LocalStore.weightsBox);
    expect(maps, hasLength(1));
    expect(maps.first['id'], 'w1');
    expect(maps.first['weightKg'], 68.5);
  });

  test('SettingsController defaults and persists themeMode & accentColor', () async {
    final controller = SettingsController();
    expect(controller.themeMode, ThemeMode.system);
    expect(controller.accentColor, AppPalette.kleinBlue);

    var notifications = 0;
    controller.addListener(() => notifications++);

    await controller.setThemeMode(ThemeMode.dark);
    await controller.setAccentColor(const Color(0xFF22C55E));
    expect(notifications, 2);

    await LocalStore.close();
    await LocalStore.initForTest(tempDir.path);

    final reloaded = SettingsController();
    expect(reloaded.themeMode, ThemeMode.dark);
    expect(reloaded.accentColor, const Color(0xFF22C55E));
  });
}
