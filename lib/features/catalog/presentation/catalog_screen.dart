import 'package:flutter/material.dart';
import '../../../shared/widgets/state_views.dart';

/// Product catalog & filtering shell ready to connect to `GET /products` and `GET /categories`.
class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nông sản OCOP')),
      body: const EmptyStateView(
        icon: Icons.storefront_rounded,
        title: 'Danh mục nông sản OCOP',
        subtitle:
            'Sẵn sàng đấu nối GET /categories và GET /products kèm bộ lọc hạng sao OCOP 3★–5★.',
      ),
    );
  }
}
