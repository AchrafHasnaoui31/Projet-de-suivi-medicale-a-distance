import 'package:flutter/material.dart';

/// Clinical SaaS palette: deep teal + slate neutrals (readable, professional).
class AppColors {
  // Brand — teal spectrum
  static Color primary = const Color(0xFF0F766E);
  static Color primaryDark = const Color(0xFF115E59);
  static Color primaryLight = const Color(0xFF14B8A6);
  static Color accent = const Color(0xFF059669);

  static Color secondary = const Color(0xFF0891B2);
  static Color secondaryDark = const Color(0xFF0E7490);
  static Color tertiary = const Color(0xFF6366F1);
  static Color healthGreen = const Color(0xFF10B981);

  // Surfaces
  static Color background = const Color(0xFFF8FAFC);
  static Color surface = const Color(0xFFFFFFFF);
  static Color cardBackground = const Color(0xFFFFFFFF);
  static Color scaffoldBackground = const Color(0xFFF1F5F9);

  // Text
  static Color textPrimary = const Color(0xFF0F172A);
  static Color textSecondary = const Color(0xFF475569);
  static Color textTertiary = const Color(0xFF94A3B8);
  static Color textWhite = const Color(0xFFFFFFFF);
  static Color textDark = const Color(0xFF1E293B);

  // Status
  static Color success = const Color(0xFF10B981);
  static Color warning = const Color(0xFFF59E0B);
  static Color error = const Color(0xFFEF4444);
  static Color info = const Color(0xFF0EA5E9);

  static Color statusNormal = const Color(0xFF10B981);
  static Color statusWarning = const Color(0xFFF59E0B);
  static Color statusHigh = const Color(0xFFF97316);
  static Color statusCritical = const Color(0xFFEF4444);

  static List<Color> primaryGradient = [
    const Color(0xFF0F766E),
    const Color(0xFF0D9488),
    const Color(0xFF059669),
  ];

  static List<Color> cardGradient = [
    const Color(0xFFFFFFFF),
    const Color(0xFFF8FAFC),
  ];

  static List<Color> healthGradient = [
    const Color(0xFF10B981),
    const Color(0xFF059669),
    const Color(0xFF0D9488),
  ];

  static List<Color> splashGradient = [
    const Color(0xFF134E4A),
    const Color(0xFF0F766E),
    const Color(0xFF0D9488),
  ];

  static Color shadow = const Color(0x400F172A);
  static Color shadowLight = const Color(0x1A475569);

  static Color border = const Color(0xFFE2E8F0);
  static Color borderLight = const Color(0xFFF1F5F9);

  static Color iconPrimary = const Color(0xFF0F766E);
  static Color iconSecondary = const Color(0xFF10B981);
  static Color iconAccent = const Color(0xFF0891B2);

  static Color medicalBlue = const Color(0xFF0D9488);
  static Color vibrantGreen = const Color(0xFF10B981);
  static Color calmBlue = const Color(0xFFF0FDFA);
  static Color freshGreen = const Color(0xFFF0FDF4);

  static Color blue = primary;
  static Color darkBlue = primaryDark;
  static Color grey = textSecondary;
  static Color textGrey = textSecondary;
  static Color textBlack = textPrimary;
}
