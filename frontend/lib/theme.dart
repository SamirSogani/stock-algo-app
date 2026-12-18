import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AppColors {
  static const background = Colors.black;
  static const surface = Color(0xFF0D0D0D);
  static const border = Color(0xFF1F1F1F);
  static const grid = Color(0xFF161616);
  static const textPrimary = Color(0xFFE6E6E6);
  static const textMuted = Color(0xFF8A8A8A);
  static const up = Color(0xFF26A69A);
  static const down = Color(0xFFEF5350);
  static const accent = Color(0xFFF5A623);

  static Color forChange(num v) => v >= 0 ? up : down;
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
    colorScheme: base.colorScheme.copyWith(
      surface: AppColors.background,
      primary: AppColors.accent,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerColor: AppColors.border,
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ),
  );
}

final _price = NumberFormat('#,##0.00');
final _volume = NumberFormat.compact();

String fmtPrice(num v) => _price.format(v);
String fmtVolume(num v) => _volume.format(v);
String fmtSigned(num v) => '${v >= 0 ? '+' : ''}${_price.format(v)}';
String fmtPct(num v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)}%';

/// Monospaced figures so columns of prices line up.
const tabular = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
