import 'package:flutter/material.dart';

/// Central color source (no hard-coded colors anywhere else).
class AppPalette {
  final Color bg;
  final Color primary;
  final Color onPrimary;
  final Color text;
  final Color textMuted;
  final Color stroke;
  final Color icon;
  final Color textFieldBG;
  final Color off;

  const AppPalette({
    required this.bg,
    required this.primary,
    required this.onPrimary,
    required this.text,
    required this.textMuted,
    required this.stroke,
    required this.icon,
    required this.textFieldBG,
    required this.off,
  });

  /// LIGHT COOL THEME
  factory AppPalette.light() => const AppPalette(
        bg: Color(0xFFFFFFFF),
        primary: Color(0xFFE53935), // A strong red color
        onPrimary: Color(0xFFFFFFFF),
        text: Color(0xFF1A1A1A),
        textMuted: Color(0xFF8A8A8A),
        stroke: Color(0xFFE53935), // Red stroke for buttons
        icon: Color(0xFF1A1A1A),
        textFieldBG: Color.fromARGB(255, 255, 182, 182), // Light red/pinkish for text fields
        off: Color.fromARGB(255, 231, 231, 231)
      );
}

/// Theme extension so we can read colors anywhere via: `context.appColors`.
class AppColors extends ThemeExtension<AppColors> {
  final AppPalette palette;
  const AppColors(this.palette);

  @override
  AppColors copyWith({AppPalette? palette}) =>
      AppColors(palette ?? this.palette);

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    // Simple switch—no morphing needed.
    return t < 0.5 ? this : other;
  }
}

extension AppColorX on BuildContext {
  AppPalette get appColors =>
      Theme.of(this).extension<AppColors>()!.palette;
}