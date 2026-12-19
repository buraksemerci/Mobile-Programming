import 'package:flutter/material.dart';

/// Colour tokens of the FBD design system ("Matchday" mode).
abstract final class FbdColors {
  static const ink = Color(0xFF14293A);
  static const paper = Color(0xFFF3ECD9);
  static const raised = Color(0xFFFAF6EC);
  static const sunken = Color(0xFFE6DCC2);
  static const accent = Color(0xFFB92D23);
  static const textSecondary = Color(0xFF4E5D69);
  static const disabledFill = Color(0xFFD3C6A6);
  static const disabledText = Color(0xFF8E99A1);
  static const tierGold = Color(0xFFD9A421);
  static const coinLight = Color(0xFFF6D56B);
  static const tierSilver = Color(0xFFA3AEB6);
  static const tierBronze = Color(0xFFB4703F);

  /// Table tint while I lead. Ink itself only turns the paper grey.
  static const glowMine = Color(0xFF2F7DB8);
  static const scrim = Color(0x7314293A);
}

/// Text styles of the FBD design system. Colours are set where they are used.
abstract final class FbdText {
  static const timer = TextStyle(
    fontFamily: 'Anton',
    fontSize: 112,
    height: 100 / 112,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: -2,
  );
  static const rating = TextStyle(
    fontFamily: 'Anton',
    fontSize: 72,
    height: 66 / 72,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: -1,
  );
  static const titleL = TextStyle(
    fontFamily: 'Anton',
    fontSize: 36,
    height: 1,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const titleM = TextStyle(
    fontFamily: 'Anton',
    fontSize: 24,
    height: 26 / 24,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0.2,
  );
  static const bodyM = TextStyle(
    fontFamily: 'Inter',
    fontSize: 16,
    letterSpacing: 0,
    height: 22 / 16,
    leadingDistribution: TextLeadingDistribution.even,
    fontVariations: [FontVariation.weight(500)],
  );
  static const bodyS = TextStyle(
    fontFamily: 'Inter',
    fontSize: 14,
    letterSpacing: 0,
    height: 20 / 14,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const button = TextStyle(
    fontFamily: 'Inter',
    fontSize: 16,
    letterSpacing: 0,
    height: 20 / 16,
    leadingDistribution: TextLeadingDistribution.even,
    fontVariations: [FontVariation.weight(700)],
  );
  static const labelM = TextStyle(
    fontFamily: 'IBMPlexMono',
    fontSize: 12,
    height: 16 / 12,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0.6,
  );
  static const labelS = TextStyle(
    fontFamily: 'IBMPlexMono',
    fontSize: 11,
    height: 14 / 11,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0.6,
  );
}

/// Upper case for player and club names, which are Turkish: i becomes İ.
String nameUpperCase(String name) => name.replaceAll('i', 'İ').toUpperCase();

ThemeData buildTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: FbdColors.ink,
    primary: FbdColors.accent,
    onPrimary: FbdColors.paper,
    surface: FbdColors.paper,
    onSurface: FbdColors.ink,
  ),
  scaffoldBackgroundColor: FbdColors.paper,
  fontFamily: 'Inter',
);
