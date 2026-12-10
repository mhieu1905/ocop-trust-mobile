import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

/// Displays an OCOP star certification pill (3★, 4★, or 5★) in Harvest Gold.
class OcopStarBadge extends StatelessWidget {
  const OcopStarBadge({super.key, required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.brandGoldSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.star_rounded,
            size: 14,
            color: AppColors.brandGold,
          ),
          const SizedBox(width: 4),
          Text(
            'OCOP $stars★',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.brandGold,
            ),
          ),
        ],
      ),
    );
  }
}
