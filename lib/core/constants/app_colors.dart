import 'package:flutter/material.dart';

/// Brand palette. Dark theme is the default (matches the reference look);
/// the light theme reuses the same green/lime accents on white.
class AppColors {
  AppColors._();

  static const Color primaryBackground = Color(0xFF000000);
  static const Color secondaryBackground = Color(0xFF171717);
  static const Color cardBackground = Color(0xFF171717);
  static const Color primaryText = Color(0xFFFFFFFF);
  static const Color secondaryText = Color(0xFFA7A7A7);
  static const Color primaryGreen = Color(0xFF00A878);
  static const Color accentLime = Color(0xFFB7F34A);
  static const Color borderColor = Color(0xFF303030);

  static const Color error = Color(0xFFFF5C5C);
  static const Color warning = Color(0xFFFFB800);
  static const Color success = Color(0xFF00A878);
  static const Color info = Color(0xFF38BDF8);

  // Light theme surfaces.
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightSubtext = Color(0xFF64748B);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightAccent = Color(0xFF2563EB);

  static const Color shopifyGreen = Color(0xFF96BF48);
}
