import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'palette.dart';

ThemeData buildAppTheme() {
  const scheme = ColorScheme.light(
    primary: Palette.accent,
    onPrimary: Palette.onAccent,
    secondary: Palette.accent,
    onSecondary: Palette.onAccent,
    error: Palette.late,
    surface: Palette.card,
    onSurface: Palette.text,
    surfaceContainerHighest: Palette.soft,
    outline: Palette.outline,
    surfaceContainerHigh: Palette.card,
    surfaceContainerLow: Palette.card,
    primaryContainer: Palette.soft,
    onPrimaryContainer: Palette.text,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppText.family,
    scaffoldBackgroundColor: Palette.page,
    splashFactory: InkSparkle.splashFactory,
  );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.l),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Palette.text,
      displayColor: Palette.text,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Palette.page,
      foregroundColor: Palette.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: AppText.heading(),
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Palette.bar,
      indicatorColor: Palette.soft,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => AppText.caption(
          s.contains(WidgetState.selected) ? Palette.accent : Palette.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? Palette.accent
              : Palette.muted,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: Palette.card, shape: rounded),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Palette.page,
      showDragHandle: true,
      dragHandleColor: Palette.outline,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.l)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.card,
      labelStyle: AppText.label(),
      hintStyle: AppText.body(Palette.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.s),
        borderSide: const BorderSide(color: Palette.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.s),
        borderSide: const BorderSide(color: Palette.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.s),
        borderSide: const BorderSide(color: Palette.accent, width: 2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.accent,
        minimumSize: const Size(minTap, minTap),
        textStyle: AppText.strong(Palette.accent),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? Palette.onAccent
            : Palette.outline,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? Palette.accent : Palette.track,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Palette.text,
      actionTextColor: Palette.soft,
      contentTextStyle: AppText.label(Palette.onAccent),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.s),
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: Palette.card,
      shape: rounded,
    ),
    dividerColor: Palette.line,
  );
}
