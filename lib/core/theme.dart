import 'package:flutter/material.dart';

/// Central color source (no hard-coded colors anywhere else).
/// Add warm mode later by extending AppPalette.
class AppPalette {
  final Color bg;          
  final Color primary;     
  final Color onPrimary;   
  final Color text;        
  final Color textMuted;   
  final Color stroke;         
  final Color icon;


  const AppPalette({
    required this.bg,
    required this.primary,
    required this.onPrimary,
    required this.text,
    required this.textMuted,
    required this.stroke,
    required this.icon,


  });

  /// LIGHT COOL
  factory AppPalette.light() => const AppPalette(
        bg: Color.fromARGB(255, 250, 250, 250),
        primary: Color.fromARGB(255, 255, 13, 13),
        onPrimary: Color.fromARGB(255, 255, 134, 134),
        text: Color.fromARGB(255, 0, 0, 0),
        textMuted: Color.fromARGB(255, 48, 47, 47),
        stroke: Color.fromARGB(255, 213, 213, 214),
        icon: Color.fromARGB(255, 0, 0, 0),

      );

  
}

/// Theme extension so we can read colors anywhere via:
/// `context.appColors`.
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
