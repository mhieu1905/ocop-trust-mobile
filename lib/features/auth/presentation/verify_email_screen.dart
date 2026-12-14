import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/surface_card.dart';
import 'auth_controller.dart';

/// 6-digit email OTP verification screen wired to `POST /auth/verify-email`
/// and `POST /auth/resend-verification-otp`.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  int _cooldownSeconds = 60;
  Timer? _cooldownTimer;
  bool _isResending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authControllerProvider.notifier).clearError();
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final success = await ref.read(authControllerProvider.notifier).verifyEmail(
          email: widget.email,
          otp: _otpController.text,
        );

    if (success && mounted) {
      context.go('/');
    }
  }

  Future<void> _resendOtp() async {
    if (_cooldownSeconds > 0 || _isResending) {
      return;
    }
    setState(() => _isResending = true);
    final message = await ref
        .read(authControllerProvider.notifier)
        .resendVerificationOtp(email: widget.email);
    if (!mounted) {
      return;
    }
    setState(() => _isResending = false);
    if (message != null) {
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Xác thực email')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.brandPrimarySoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.brandPrimary.withValues(alpha: 0.16),
                      width: 6,
                    ),
                  ),
                  child: const Icon(
                    Icons.mark_email_read_outlined,
                    size: 32,
                    color: AppColors.brandPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Nhập mã xác thực OTP',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Chúng tôi đã gửi mã OTP gồm 6 chữ số đến địa chỉ ${widget.email}.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              SurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (authState.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.statusDangerSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            authState.errorMessage!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.statusDanger,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 10,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Mã OTP 6 số',
                          hintText: '000000',
                          counterText: '',
                        ),
                        validator: (value) {
                          final text = value?.trim() ?? '';
                          if (text.length != 6) {
                            return 'Vui lòng nhập đủ 6 chữ số OTP';
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 22),
                      ElevatedButton(
                        onPressed: authState.isLoading ? null : _submit,
                        child: authState.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Xác nhận & Kích hoạt tài khoản'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed:
                    (_cooldownSeconds > 0 || _isResending) ? null : _resendOtp,
                child: Text(
                  _cooldownSeconds > 0
                      ? 'Gửi lại mã OTP sau ${_cooldownSeconds}s'
                      : 'Gửi lại mã OTP',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
