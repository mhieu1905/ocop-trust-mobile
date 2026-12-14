import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

/// Displays an OCOP star certification pill (3★, 4★, or 5★) in Harvest Gold.
class OcopStarBadge extends StatelessWidget {
  const OcopStarBadge({
    super.key,
    required this.stars,
    this.compact = false,
  });

  final int stars;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandGoldSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.brandGold.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.workspace_premium_rounded,
            size: compact ? 12 : 14,
            color: AppColors.brandGoldDark,
          ),
          const SizedBox(width: 3),
          Text(
            compact ? 'OCOP $stars★' : 'OCOP $stars sao',
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
              color: AppColors.brandGoldDark,
            ),
          ),
        ],
      ),
    );
  }
}
