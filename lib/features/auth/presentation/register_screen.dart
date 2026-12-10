import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/state_views.dart';

/// Placeholder registration screen ready to connect to `POST /auth/register` & OTP verification.
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đăng ký tài khoản')),
      body: EmptyStateView(
        icon: Icons.person_add_alt_1_rounded,
        title: 'Đăng ký tài khoản OCOP-Trust',
        subtitle:
            'Màn hình đăng ký & xác thực OTP email (POST /auth/register, POST /auth/verify-email) đã sẵn sàng để triển khai.',
        actionLabel: 'Quay lại đăng nhập',
        onAction: () => context.pop(),
      ),
    );
  }
}
