import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Displays the current grapheme count inside an input's suffix area.
class InlineCharacterCounter extends StatelessWidget {
  const InlineCharacterCounter({
    super.key,
    required this.controller,
    required this.maxLength,
  });

  final TextEditingController controller;
  final int maxLength;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              '${value.text.characters.length}/$maxLength',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w400,
                  ),
            ),
          ),
        ),
      );
}
