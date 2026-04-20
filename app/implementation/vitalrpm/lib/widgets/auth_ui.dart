import 'package:flutter/material.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';

/// Shared visuals for login / register (pro “sheet over hero” layout).
abstract final class AuthUi {
  static const double sheetTopRadius = 28;
  static const double overlapLift = 28;

  static BoxDecoration heroGradientDecoration() => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.primaryGradient,
          stops: const [0.0, 0.5, 1.0],
        ),
      );

  static BoxDecoration sheetDecoration() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(sheetTopRadius),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.12),
            blurRadius: 40,
            offset: const Offset(0, -12),
          ),
        ],
      );

  /// Standard bordered field used on auth screens.
  static BoxDecoration fieldShell() => BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppStyles.radiusLarge),
        border: Border.all(color: AppColors.border),
      );

  static Widget fieldLabel(String text, {bool required = true}) {
    return RichText(
      text: TextSpan(
        style: AppStyles.bodyMedium.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        children: [
          TextSpan(text: text),
          if (required)
            TextSpan(
              text: ' *',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
                fontSize: (AppStyles.bodyMedium.fontSize ?? 14) + 1,
              ),
            ),
        ],
      ),
    );
  }

  static InputDecoration inlineFieldDecoration({
    required String hint,
    Widget? prefix,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: prefix,
      suffixIcon: suffix,
      border: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: AppStyles.bodyMedium.copyWith(color: AppColors.textTertiary),
    );
  }
}
