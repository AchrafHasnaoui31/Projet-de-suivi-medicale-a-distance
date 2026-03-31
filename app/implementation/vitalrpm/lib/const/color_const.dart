import 'package:flutter/material.dart';

class AppColors {
  // Primary Brand Colors - Enhanced Green & Blue Healthcare Theme
  static Color primary = const Color(0xFF0EA5E9); // Sky Blue Primary
  static Color primaryDark = const Color(0xFF0284C7); // Deeper Sky Blue
  static Color primaryLight = const Color(0xFF38BDF8); // Lighter Sky Blue
  static Color accent = const Color(0xFF10B981); // Health Green Accent
  
  // Secondary Brand Colors
  static Color secondary = const Color(0xFF06B6D4); // Cyan Blue
  static Color secondaryDark = const Color(0xFF0891B2); // Darker Cyan
  static Color tertiary = const Color(0xFF8B5CF6); // Purple Accent
  static Color healthGreen = const Color(0xFF22C55E); // Vibrant Health Green
  
  // Background Colors - Soft Blue-Green Theme
  static Color background = const Color(0xFFF8FAFC); // Very Light Blue
  static Color surface = const Color(0xFFFFFFFF); // Pure White
  static Color cardBackground = const Color(0xFFFFFFFF);
  static Color scaffoldBackground = const Color(0xFFF1F5F9); // Light Blue Gray
  
  // Text Colors - Professional Healthcare Theme
  static Color textPrimary = const Color(0xFF0F172A); // Deep Blue Gray
  static Color textSecondary = const Color(0xFF475569); // Medium Blue Gray
  static Color textTertiary = const Color(0xFF94A3B8); // Light Blue Gray
  static Color textWhite = const Color(0xFFFFFFFF);
  static Color textDark = const Color(0xFF1E293B);
  
  // Status Colors - Healthcare Focused
  static Color success = const Color(0xFF22C55E); // Vibrant Health Green
  static Color warning = const Color(0xFFF59E0B); // Amber
  static Color error = const Color(0xFFEF4444); // Red
  static Color info = const Color(0xFF0EA5E9); // Sky Blue
  
  // Health Status Colors
  static Color statusNormal = const Color(0xFF22C55E); // Vibrant Health Green
  static Color statusWarning = const Color(0xFFF59E0B); // Amber
  static Color statusHigh = const Color(0xFFF97316); // Orange
  static Color statusCritical = const Color(0xFFEF4444); // Red
  
  // Gradient Colors - Beautiful Blue-Green Blends
  static List<Color> primaryGradient = [
    const Color(0xFF0EA5E9), // Sky Blue
    const Color(0xFF06B6D4), // Cyan Blue
    const Color(0xFF22C55E), // Health Green
  ];
  
  static List<Color> cardGradient = [
    const Color(0xFFFFFFFF),
    const Color(0xFFF8FAFC),
  ];
  
  static List<Color> healthGradient = [
    const Color(0xFF22C55E), // Health Green
    const Color(0xFF10B981), // Deeper Health Green
    const Color(0xFF0EA5E9), // Sky Blue
  ];
  
  static List<Color> splashGradient = [
    const Color(0xFF0EA5E9), // Sky Blue
    const Color(0xFF0284C7), // Deeper Sky Blue
    const Color(0xFF06B6D4), // Cyan Blue
  ];
  
  // Shadow Colors
  static Color shadow = const Color(0x1A0F172A); // Deep Blue Gray with 10% opacity
  static Color shadowLight = const Color(0x0D475569); // Medium Blue Gray with 5% opacity
  
  // Border Colors
  static Color border = const Color(0xFFE2E8F0); // Light Blue Gray
  static Color borderLight = const Color(0xFFF1F5F9); // Very Light Blue Gray
  
  // Icon Colors
  static Color iconPrimary = const Color(0xFF0EA5E9); // Sky Blue
  static Color iconSecondary = const Color(0xFF22C55E); // Health Green
  static Color iconAccent = const Color(0xFF06B6D4); // Cyan Blue
  
  // Healthcare Specific Colors
  static Color medicalBlue = const Color(0xFF0EA5E9); // Primary Medical Blue
  static Color vibrantGreen = const Color(0xFF22C55E); // Vibrant Health Green
  static Color calmBlue = const Color(0xFFF0F9FF); // Very Light Sky Blue
  static Color freshGreen = const Color(0xFFF0FDF4); // Very Light Health Green
  
  // Legacy Colors (for backward compatibility)
  static Color blue = primary;
  static Color darkBlue = primaryDark;
  static Color grey = textSecondary;
  static Color textGrey = textSecondary;
  static Color textBlack = textPrimary;
}
