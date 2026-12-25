import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:material_ui/material_ui.dart';

class SettingsController extends ChangeNotifier {
  SettingsController() {
    final modeName = LocalStore.readSetting<String>(
      _themeModeKey,
      ThemeMode.system.name,
    );
    _themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => ThemeMode.system,
    );
    _accentColorValue = LocalStore.readSetting<int>(
      _accentColorKey,
      AppPalette.kleinBlue.toARGB32(),
    );
  }

  static const _themeModeKey = 'themeMode';
  static const _accentColorKey = 'accentColor';

  late ThemeMode _themeMode;
  late int _accentColorValue;

  ThemeMode get themeMode => _themeMode;
  Color get accentColor => Color(_accentColorValue);

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await LocalStore.writeSetting(_themeModeKey, mode.name);
  }

  Future<void> setAccentColor(Color color) async {
    final value = color.toARGB32();
    if (_accentColorValue == value) return;
    _accentColorValue = value;
    notifyListeners();
    await LocalStore.writeSetting(_accentColorKey, value);
  }
}
