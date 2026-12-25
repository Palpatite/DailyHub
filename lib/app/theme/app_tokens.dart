import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:material_ui/material_ui.dart';

class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.muted,
    required this.cardBorder,
    required this.elevated,
  });

  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color muted;
  final Color cardBorder;
  final Color elevated;

  static const light = AppTokens(
    success: AppPalette.success,
    warning: AppPalette.warning,
    danger: AppPalette.danger,
    info: AppPalette.info,
    muted: Color(0xFF6B7280),
    cardBorder: Color(0x0D000000),
    elevated: AppPalette.lightElevated,
  );

  static const dark = AppTokens(
    success: AppPalette.success,
    warning: AppPalette.warning,
    danger: AppPalette.danger,
    info: AppPalette.info,
    muted: Color(0xFF8E8E93),
    cardBorder: Color(0x0FFFFFFF),
    elevated: AppPalette.darkElevated,
  );

  @override
  AppTokens copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? muted,
    Color? cardBorder,
    Color? elevated,
  }) {
    return AppTokens(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      muted: muted ?? this.muted,
      cardBorder: cardBorder ?? this.cardBorder,
      elevated: elevated ?? this.elevated,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
    );
  }
}

extension AppTokensX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
}
