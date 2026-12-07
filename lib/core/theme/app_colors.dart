import 'package:flutter/material.dart';

/// Centralized color palette following high-contrast, modern minimalist design.
class AppColors {
  AppColors._();

  // Dark Theme Surfaces (OLED & Dark Mode friendly)
  static const Color darkBackground = Color(0xFF090B0E);
  static const Color darkSurface = Color(0xFF13171D);
  static const Color darkCard = Color(0xFF1B2028);
  static const Color darkCardHover = Color(0xFF242A35);
  static const Color darkBorder = Color(0xFF28303E);

  // Light Theme Surfaces
  static const Color lightBackground = Color(0xFFF7F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5E7EB);

  // Brand & Accent Colors
  static const Color primaryBlue = Color(0xFF2563EB); // Modern Cobalt Blue
  static const Color accentIndigo = Color(0xFF4F46E5);
  static const Color vibrantCyan = Color(0xFF06B6D4);

  // Financial / Market / Alert Indicators
  static const Color marketGain = Color(0xFF10B981); // Emerald Green (Dark mode)
  static const Color marketGainLight = Color(0xFF047857); // High-contrast Emerald (Light mode)
  static const Color marketLoss = Color(0xFFEF4444); // Crimson Red (Dark mode)
  static const Color marketLossLight = Color(0xFFB91C1C); // High-contrast Red (Light mode)
  static const Color breakingAlert = Color(0xFFF59E0B); // Amber / Breaking news

  // High-contrast adaptive helpers (WCAG AA >= 4.5:1)
  static Color marketGainFor(bool isDark) => isDark ? marketGain : marketGainLight;
  static Color marketLossFor(bool isDark) => isDark ? marketLoss : marketLossLight;
  static Color accentFor(bool isDark) =>
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);

  // Text Colors Dark
  static const Color darkTextPrimary = Color(0xFFF3F4F6);
  static const Color darkTextSecondary = Color(0xFF9CA3AF);
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // Text Colors Light
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF4B5563);
  static const Color lightTextMuted = Color(0xFF5B6472);

  // Tag Category Colors
  static const Color tagCountryBg = Color(0xFF1E293B);
  static const Color tagCompanyBg = Color(0xFF142922);
  static const Color tagOrgBg = Color(0xFF291F37);
  static const Color tagGeneralBg = Color(0xFF262626);
}
