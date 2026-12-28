import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Primary brand color - energetic orange for sports
  static const Color primary = Color(0xFFFF6B35);
  static const Color primaryLight = Color(0xFFFF8A5C);
  static const Color primaryDark = Color(0xFFE55A2B);

  // Secondary - calm blue for maps and data
  static const Color secondary = Color(0xFF2196F3);
  static const Color secondaryLight = Color(0xFF64B5F6);
  static const Color secondaryDark = Color(0xFF1976D2);

  // Activity type colors
  static const Color running = Color(0xFFFF6B35);
  static const Color hiking = Color(0xFF4CAF50);
  static const Color trekking = Color(0xFF795548);

  // Status colors
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFC107);
  static const Color error = Color(0xFFF44336);
  static const Color info = Color(0xFF2196F3);

  // Backgrounds
  static const Color backgroundLight = Color(0xFFFAFAFA);
  static const Color backgroundDark = Color(0xFF121212);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF1E1E1E);

  // Text
  static const Color textPrimaryLight = Color(0xFF212121);
  static const Color textSecondaryLight = Color(0xFF757575);
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondaryDark = Color(0xFFB3B3B3);

  // Map overlay colors (semi-transparent)
  static const Color mapOverlay = Color(0x80000000);
  static const Color trackLine = Color(0xFFFF6B35);
  static const Color trackLineGlow = Color(0x40FF6B35);
}
