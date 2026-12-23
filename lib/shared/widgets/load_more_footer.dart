import 'package:flutter/material.dart';

class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.isLoading,
    required this.hasError,
    required this.onLoadMore,
  });

  final bool isLoading;
  final bool hasError;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (hasError) const Text('Không thể tải thêm dữ liệu.'),
        TextButton(
          onPressed: isLoading ? null : onLoadMore,
          child: Text(
            isLoading
                ? 'Đang tải thêm…'
                : hasError
                    ? 'Thử lại'
                    : 'Tải thêm',
          ),
        ),
      ],
    );
  }
}
