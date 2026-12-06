import 'package:flutter/material.dart';

class C {
  static const bg = Color(0xFF0B0F24);
  static const surface = Color(0xFF151A3F);
  static const surface2 = Color(0xFF1F2552);
  static const text = Color(0xFFF4F6FF);
  static const muted = Color(0xFFA9B0D6);
  static const accent = Color(0xFF6CB6F0);
  static const onAccent = Color(0xFF07102B);
  static const blue = Color(0xFF2A35D8);
  static const ok = Color(0xFF6FD0A0);
  static const error = Color(0xFFFF8A80);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: C.accent,
    onPrimary: C.onAccent,
    secondary: C.accent,
    onSecondary: C.onAccent,
    surface: C.bg,
    onSurface: C.text,
    surfaceContainerHighest: C.surface2,
    error: C.error,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    appBarTheme: const AppBarTheme(backgroundColor: C.bg, elevation: 0, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0E1330),
      indicatorColor: C.surface2,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      hintStyle: const TextStyle(color: C.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    sliderTheme: const SliderThemeData(trackHeight: 4, thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6)),
  );
}

const sectionStyle = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
const mutedStyle = TextStyle(color: C.muted, fontSize: 13);
