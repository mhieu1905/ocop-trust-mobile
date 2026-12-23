import 'package:flutter/material.dart';

/// Official OCOP-Trust color tokens — Warm Organic Forest Green, Harvest Gold,
/// and high-contrast Crimson pricing for clear visual hierarchy.
class AppColors {
  AppColors._();

  // Brand Primary — Deep Organic Forest Green
  static const Color brandPrimary = Color(0xFF1B5E3F);
  static const Color brandPrimaryDark = Color(0xFF14472F);
  static const Color brandPrimaryDeep = Color(0xFF0E3523);
  static const Color brandPrimaryLight = Color(0xFF2E7D55);
  static const Color brandPrimarySoft = Color(0xFFE3F3EA);
  static const Color brandPrimaryTint = Color(0xFFF3F9F5);

  // Brand Accent — Harvest Gold (OCOP Badges & Primary Purchase CTAs)
  static const Color brandGold = Color(0xFFD49A1A);
  static const Color brandGoldDark = Color(0xFF8C5F08);
  static const Color brandGoldSoft = Color(0xFFFEF3C7);
  static const Color brandGoldTint = Color(0xFFFFFBF0);
  static const Color brandGoldCta = Color(0xFFF5C84C);
  static const Color brandGoldCtaText = Color(0xFF231F16);

  // Commerce Pricing Accent — Distinct Crimson for instant scannability
  static const Color priceRed = Color(0xFFC81E1E);

  // Surfaces & Borders — Warm Mint-Cream Canvas
  static const Color surfaceCanvas = Color(0xFFF6FAF7);
  static const Color headerMintTop = Color(0xFFE7F4EC);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFEFF4F0);
  static const Color borderSubtle = Color(0xFFE4EBE6);
  static const Color borderLight = Color(0xFFF0F5F2);

  // Typography — Warm Deep Charcoal
  static const Color textPrimary = Color(0xFF141D18);
  static const Color textSecondary = Color(0xFF55635C);
  static const Color textMuted = Color(0xFF8D9C94);

  // Semantic Status
  static const Color statusSuccess = Color(0xFF1B5E3F);
  static const Color statusSuccessSoft = Color(0xFFE3F3EA);
  static const Color statusWarning = Color(0xFFD97706);
  static const Color statusWarningSoft = Color(0xFFFEF3C7);
  static const Color statusWarningTint = Color(0xFFFFF4E8);
  static const Color statusDanger = Color(0xFFDC2626);
  static const Color statusDangerSoft = Color(0xFFFEE2E2);
  static const Color statusInfo = Color(0xFF0F766E);
  static const Color statusInfoSoft = Color(0xFFCCFBF1);

  // Shadows
  static Color get shadowSoft => const Color(0xFF0E2419).withValues(alpha: 0.05);
  static Color get shadowMedium =>
      const Color(0xFF0E2419).withValues(alpha: 0.09);
  static Color get brandGlow => brandPrimary.withValues(alpha: 0.22);
}
