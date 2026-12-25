import 'package:material_ui/material_ui.dart';

class AppPalette {
  const AppPalette._();

  static const brand = Color(0xFF7C3AED);
  static const kleinBlue = Color(0xFF002FA7);
  static const success = Color(0xFF22C55E);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFEF4444);
  static const info = Color(0xFF3B82F6);

  static const darkBackground = Color(0xFF0C0C0E);
  static const darkSurface = Color(0xFF151518);
  static const lightBackground = Color(0xFFF7F7F9);
  static const lightSurface = Color(0xFFFFFFFF);

  static const List<Color> accentChoices = [
    brand,
    kleinBlue,
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFFEC4899),
  ];

  static const List<Color> habitColors = [
    brand,
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    kleinBlue,
    Color(0xFF06B6D4),
    Color(0xFFEC4899),
    Color(0xFF84CC16),
  ];
}
