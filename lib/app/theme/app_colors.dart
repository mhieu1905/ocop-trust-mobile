import 'package:flutter/material.dart';

/// Official OCOP-Trust color tokens synchronized with `ocop-trust-web`.
class AppColors {
  AppColors._();

  // Brand Primary — Forest Green
  static const Color brandPrimary = Color(0xFF15803D);
  static const Color brandPrimaryDark = Color(0xFF166534);
  static const Color brandPrimarySoft = Color(0xFFDCFCE7);

  // Brand Accent — Harvest Gold (OCOP Stars & Pending Badges)
  static const Color brandGold = Color(0xFFD97706);
  static const Color brandGoldSoft = Color(0xFFFEF3C7);

  // Surfaces & Borders
  static const Color surfaceCanvas = Color(0xFFF8FAFC);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color borderSubtle = Color(0xFFE2E8F0);

  // Typography
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  // Semantic Status
  static const Color statusSuccess = Color(0xFF15803D);
  static const Color statusWarning = Color(0xFFD97706);
  static const Color statusDanger = Color(0xFFDC2626);
  static const Color statusDangerSoft = Color(0xFFFEE2E2);
}
