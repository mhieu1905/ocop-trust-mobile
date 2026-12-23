import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

class ReviewRatingSelector extends StatelessWidget {
  const ReviewRatingSelector({
    super.key,
    required this.rating,
    required this.onChanged,
  });

  final int rating;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final star = index + 1;
        final isSelected = star == rating;
        void selectRating() => onChanged(star);

        return Semantics(
          container: true,
          excludeSemantics: true,
          label: '$star sao',
          button: true,
          enabled: true,
          selected: isSelected,
          inMutuallyExclusiveGroup: true,
          onTap: selectRating,
          child: IconButton(
            onPressed: selectRating,
            icon: Icon(
              star <= rating ? Icons.star_rounded : Icons.star_border_rounded,
              color: AppColors.brandGold,
              size: 36,
            ),
          ),
        );
      }),
    );
  }
}
