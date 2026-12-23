import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/surface_card.dart';
import 'auth_controller.dart';

/// Two-step password recovery screen wired to `POST /auth/forgot-password`
/// and `POST /auth/reset-password`.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _otpSent = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  int _resendCooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldownSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _resendCooldownSeconds = 0);
      } else {
        setState(() => _resendCooldownSeconds--);
      }
    });
  }

  Future<void> _requestOtp({bool isResend = false}) async {
    if (!isResend && !_emailFormKey.currentState!.validate()) {
      return;
    }
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      return;
    }

    final message = await ref
        .read(authControllerProvider.notifier)
        .forgotPassword(email: email);
    if (message != null && mounted) {
      setState(() => _otpSent = true);
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _submitReset() async {
    if (!_resetFormKey.currentState!.validate()) {
      return;
    }
    final message =
        await ref.read(authControllerProvider.notifier).resetPassword(
              email: _emailController.text.trim(),
              otp: _otpController.text.trim(),
              newPassword: _newPasswordController.text,
            );
    if (message != null && mounted) {
      if (ModalRoute.isCurrentOf(context) == true) {
        TextInput.finishAutofillContext();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Quên mật khẩu')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.brandPrimarySoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    _otpSent
                        ? Icons.mark_email_read_outlined
                        : Icons.lock_reset_rounded,
                    size: 32,
                    color: AppColors.brandPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _otpSent ? 'Đặt lại mật khẩu mới' : 'Khôi phục mật khẩu',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                _otpSent
                    ? 'Nhập mã OTP 6 chữ số đã gửi tới ${_emailController.text.trim()} và tạo mật khẩu mới.'
                    : 'Nhập email đã đăng ký tài khoản OCOP-Trust để nhận mã OTP 6 chữ số.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              SurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (authState.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.statusDangerSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                AppColors.statusDanger.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: AppColors.statusDanger,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                authState.errorMessage!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.statusDanger,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (!_otpSent)
                      AutofillGroup(
                        onDisposeAction: AutofillContextAction.cancel,
                        child: Form(
                          key: _emailFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: _emailController,
                                autofillHints: const [AutofillHints.email],
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _requestOtp(),
                                decoration: const InputDecoration(
                                  labelText: 'Email đã đăng ký',
                                  hintText: 'ban@example.com',
                                  prefixIcon: Icon(Icons.email_outlined),
                                ),
                                validator: (value) {
                                  final text = value?.trim() ?? '';
                                  if (text.isEmpty) {
                                    return 'Vui lòng nhập email';
                                  }
                                  if (!text.contains('@') ||
                                      !text.contains('.')) {
                                    return 'Email không đúng định dạng';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton(
                                onPressed: authState.isLoading
                                    ? null
                                    : () => _requestOtp(),
                                child: authState.isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('Gửi mã OTP'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      AutofillGroup(
                        onDisposeAction: AutofillContextAction.cancel,
                        child: Form(
                          key: _resetFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceCanvas,
                                  borderRadius: BorderRadius.circular(12),
                                  border:
                                      Border.all(color: AppColors.borderSubtle),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.alternate_email_rounded,
                                      size: 18,
                                      color: AppColors.brandPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _emailController.text.trim(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: authState.isLoading
                                          ? null
                                          : () {
                                              ref
                                                  .read(
                                                    authControllerProvider
                                                        .notifier,
                                                  )
                                                  .clearError();
                                              TextInput.finishAutofillContext(
                                                shouldSave: false,
                                              );
                                              setState(() => _otpSent = false);
                                            },
                                      child: const Text('Đổi email'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _otpController,
                                autofillHints: const [
                                  AutofillHints.oneTimeCode,
                                ],
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                maxLength: 6,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Mã OTP (6 chữ số)',
                                  hintText: 'Nhập mã OTP từ email',
                                  prefixIcon: Icon(Icons.pin_outlined),
                                  counterText: '',
                                ),
                                validator: (value) {
                                  final text = value?.trim() ?? '';
                                  if (text.length != 6) {
                                    return 'Mã OTP phải gồm đúng 6 chữ số';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _newPasswordController,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                obscureText: _obscureNew,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Mật khẩu mới',
                                  hintText: 'Tối thiểu 6 ký tự',
                                  prefixIcon:
                                      const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    tooltip: _obscureNew
                                        ? 'Hiện mật khẩu mới'
                                        : 'Ẩn mật khẩu mới',
                                    onPressed: () => setState(
                                      () => _obscureNew = !_obscureNew,
                                    ),
                                    icon: Icon(
                                      _obscureNew
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.length < 6) {
                                    return 'Mật khẩu mới tối thiểu 6 ký tự';
                                  }
                                  if (value.length > 100) {
                                    return 'Mật khẩu tối đa 100 ký tự';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _confirmPasswordController,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                obscureText: _obscureConfirm,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submitReset(),
                                decoration: InputDecoration(
                                  labelText: 'Xác nhận mật khẩu mới',
                                  prefixIcon:
                                      const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    tooltip: _obscureConfirm
                                        ? 'Hiện mật khẩu xác nhận'
                                        : 'Ẩn mật khẩu xác nhận',
                                    onPressed: () => setState(
                                      () => _obscureConfirm = !_obscureConfirm,
                                    ),
                                    icon: Icon(
                                      _obscureConfirm
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (value != _newPasswordController.text) {
                                    return 'Mật khẩu xác nhận không khớp';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton(
                                onPressed:
                                    authState.isLoading ? null : _submitReset,
                                child: authState.isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('Đặt lại mật khẩu'),
                              ),
                              const SizedBox(height: 10),
                              TextButton(
                                onPressed: (authState.isLoading ||
                                        _resendCooldownSeconds > 0)
                                    ? null
                                    : () => _requestOtp(isResend: true),
                                child: Text(
                                  _resendCooldownSeconds > 0
                                      ? 'Gửi lại mã sau ${_resendCooldownSeconds}s'
                                      : 'Gửi lại mã OTP',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
