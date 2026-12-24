import 'dart:ui' show Color, FontFeature, FontVariation, FontWeight;

import 'package:material_ui/material_ui.dart' show TextStyle;

/// "Spokojny poranek": light, calm, one green for actions. Every text
/// colour here has at least 4.5:1 on the grounds it is used on
/// (see test/theme_test.dart).
abstract final class Palette {
  static const page = Color(0xFFEEF1EC); // screen ground
  static const card = Color(0xFFFFFFFF);
  static const soft = Color(0xFFE3EEE6); // selected, tinted
  static const bar = Color(0xFFF6F8F4); // bottom navigation, sheets
  static const line = Color(0xFFDCE2DA);
  static const track = Color(0xFFDCE3DB); // empty part of a bar
  static const outline = Color(0xFF7E8F85); // button borders

  static const text = Color(0xFF1E2A24);
  static const muted = Color(0xFF55665D);
  static const disabled = Color(0xFF7E8F85);

  static const accent = Color(0xFF2F6B4F); // actions, on time
  static const late = Color(0xFF96291A); // late, delete
  static const onAccent = Color(0xFFFFFFFF);

  // Illustration colours, never used for text.
  static const apricot = Color(0xFFE8935A);
  static const sky = Color(0xFF7FA8C9);
  static const lilac = Color(0xFF8A74C4);
  static const sun = Color(0xFFE3B23C);
  static const lateSoft = Color(0xFFE08A78);
  static const shadow = Color(0x121E2A24);
}

/// Distances between things.
abstract final class Gap {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;

  /// Left and right margin of every screen.
  static const screen = 20.0;
}

abstract final class Radii {
  static const s = 14.0;
  static const m = 20.0;
  static const l = 28.0;
}

/// Smallest size of anything that can be tapped.
const minTap = 48.0;

const _family = 'Manrope';

/// Sets the variable font's `wght` axis too, not only the nominal weight.
TextStyle _style(double size, int weight, Color color, double height) =>
    TextStyle(
      fontFamily: _family,
      fontSize: size,
      fontWeight: FontWeight.values[weight ~/ 100 - 1],
      fontVariations: [FontVariation.weight(weight.toDouble())],
      color: color,
      height: height,
    );

/// Digits of equal width, so a ticking clock does not jump.
TextStyle _digits(double size, int weight, Color color) =>
    _style(size, weight, color, 1.1).copyWith(
      letterSpacing: -size * 0.03,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// All text styles of the app.
abstract final class AppText {
  static const family = _family;

  /// Name of the current stage or mission: the first thing to read.
  static TextStyle hero([Color c = Palette.text]) => _style(36, 800, c, 1.15);
  static TextStyle title([Color c = Palette.text]) => _style(28, 800, c, 1.2);
  static TextStyle heading([Color c = Palette.text]) =>
      _style(20, 800, c, 1.25);
  static TextStyle strong([Color c = Palette.text]) => _style(16, 700, c, 1.3);
  static TextStyle body([Color c = Palette.text]) => _style(16, 500, c, 1.4);
  static TextStyle label([Color c = Palette.muted]) => _style(14, 600, c, 1.35);
  static TextStyle caption([Color c = Palette.muted]) =>
      _style(13, 600, c, 1.3);

  /// Times of day and amounts.
  static TextStyle clock([Color c = Palette.text]) => _digits(108, 700, c);
  static TextStyle numberL([Color c = Palette.text]) => _digits(36, 700, c);
  static TextStyle numberM([Color c = Palette.text]) => _digits(22, 700, c);
  static TextStyle numberS([Color c = Palette.text]) => _digits(16, 700, c);

  /// Digits sized to the box they are in (the countdown ring).
  static TextStyle digits(double size, [Color c = Palette.text]) =>
      _digits(size, 700, c);
}
