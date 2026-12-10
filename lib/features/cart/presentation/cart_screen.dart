import 'package:flutter/material.dart';
import '../../../shared/widgets/state_views.dart';

/// Multi-vendor shopping cart shell ready to connect to `GET /cart`.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Giỏ hàng')),
      body: const EmptyStateView(
        icon: Icons.shopping_cart_outlined,
        title: 'Giỏ hàng đa gian hàng',
        subtitle:
            'Sẵn sàng đấu nối GET/POST/PATCH/DELETE /cart/* và thanh toán VietQR PayOS.',
      ),
    );
  }
}
