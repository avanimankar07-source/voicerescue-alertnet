import 'package:flutter/material.dart';
import '../models/incident.dart';

/// Exact Black & Emergency-Red Command Center palette.
class CommandTheme {
  static const Color bgMain = Color(0xFF050505);
  static const Color bgCard = Color(0xFF111114);
  static const Color bgSecondary = Color(0xFF18181D);
  static const Color emergencyRed = Color(0xFFFF101F);
  static const Color deepRed = Color(0xFF99000B);
  static const Color textMain = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA0A0A0);
  static const Color successGreen = Color(0xFF22C55E);
  static const Color warningOrange = Color(0xFFFF9F1C);
  static const Color infoBlue = Color(0xFF38BDF8);
  static const Color triageGrey = Color(0xFF64748B);
  static const Color borderSubtle = Color(0xFF27272E);
  static const Color borderRed = Color(0x99FF101F);

  static Color colorForTriage(TriageColor c) {
    switch (c) {
      case TriageColor.red:
        return emergencyRed;
      case TriageColor.orange:
        return warningOrange;
      case TriageColor.green:
        return successGreen;
      case TriageColor.grey:
        return triageGrey;
    }
  }

  static BoxDecoration commandPanelDecoration({
    Color borderColor = borderRed,
    double radius = 14,
    bool glow = true,
  }) {
    return BoxDecoration(
      color: bgCard,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: 1.1),
      boxShadow: glow
          ? [
              BoxShadow(
                color: emergencyRed.withValues(alpha: 0.14),
                blurRadius: 18,
                spreadRadius: 0,
              ),
            ]
          : null,
    );
  }

  static ThemeData build() {
    const scheme = ColorScheme.dark(
      primary: emergencyRed,
      onPrimary: Colors.white,
      secondary: warningOrange,
      onSecondary: Color(0xFF050505),
      surface: bgCard,
      onSurface: textMain,
      error: emergencyRed,
      onError: Colors.white,
      outline: borderSubtle,
    );

    final baseText = ThemeData.dark().textTheme.apply(
          bodyColor: textMain,
          displayColor: textMain,
          fontFamily: 'Inter',
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: bgMain,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Inter', 'Manrope', 'Segoe UI', 'Roboto', 'sans-serif'],
      textTheme: baseText.copyWith(
        titleLarge: baseText.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        titleMedium: baseText.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          color: textMain,
          height: 1.35,
        ),
        bodySmall: baseText.bodySmall?.copyWith(
          color: textSecondary,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgMain,
        foregroundColor: textMain,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderSubtle),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgSecondary,
        isDense: true,
        labelStyle: const TextStyle(color: textSecondary, fontSize: 12.5),
        hintStyle: TextStyle(color: textSecondary.withValues(alpha: 0.7), fontSize: 12.5),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: emergencyRed, width: 1.4),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: borderSubtle),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: bgCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderRed),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: bgSecondary,
        contentTextStyle: const TextStyle(color: textMain, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: borderRed),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: bgSecondary,
        selectedColor: emergencyRed,
        disabledColor: bgCard,
        side: const BorderSide(color: borderSubtle),
        labelStyle: const TextStyle(color: textMain, fontSize: 11.5, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: textMain, fontSize: 11.5, fontWeight: FontWeight.w700),
        checkmarkColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: emergencyRed,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textMain,
          side: const BorderSide(color: borderSubtle),
          backgroundColor: bgSecondary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
        ),
      ),
    );
  }
}

/// Constrains page width on tablet/desktop while keeping compact spacing.
class CommandContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  const CommandContainer({
    super.key,
    required this.child,
    this.maxWidth = 1080,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}
