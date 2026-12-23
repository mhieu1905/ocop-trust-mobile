import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/change_password_screen.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/forgot_password_screen.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/login_screen.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/register_screen.dart';

void main() {
  testWidgets('login offers credential autofill and saves only after success',
      (tester) async {
    final auth = _TestAuth();
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordScreen(),
        ),
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('Signed in')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authControllerProvider.overrideWith(() => auth)],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    const loginLabel = 'Tài khoản, email hoặc SĐT';
    _expectHint(tester, loginLabel, AutofillHints.username);
    _expectHint(tester, 'Mật khẩu', AutofillHints.password);
    await _expectVisibilityToggle(tester, 'Mật khẩu', 'mật khẩu');

    await tester.enterText(_field(loginLabel), 'test-buyer');
    await tester.enterText(_field('Mật khẩu'), 'widget-test-password');
    tester.testTextInput.log.clear();
    await _tapText(tester, 'Đăng nhập', within: ElevatedButton);
    expect(auth.loginAttempts, 1);
    expect(_saveRequests(tester), isEmpty);

    await _tapText(tester, 'Quên mật khẩu?');
    expect(find.text('Email đã đăng ký'), findsOneWidget);
    expect(
      tester.testTextInput.log.any(
        (call) =>
            call.method == 'TextInput.finishAutofillContext' &&
            call.arguments == false,
      ),
      isTrue,
    );
    expect(_saveRequests(tester), isEmpty);
    router.pop();
    await tester.pumpAndSettle();

    auth.loginSucceeds = true;
    await _tapText(tester, 'Đăng nhập', within: ElevatedButton);
    expect(find.text('Signed in'), findsOneWidget);
    expect(_saveRequests(tester), hasLength(1));
  });

  testWidgets(
      'registration uses autofill hints for new credentials and profile',
      (tester) async {
    await _openScreen(tester, const RegisterScreen());
    _expectHint(tester, 'Tên đăng nhập', AutofillHints.newUsername);
    _expectHint(tester, 'Họ và tên', AutofillHints.name);
    _expectHint(tester, 'Email', AutofillHints.email);
    _expectHint(
      tester,
      'Số điện thoại (tùy chọn)',
      AutofillHints.telephoneNumber,
    );
    _expectHint(tester, 'Mật khẩu', AutofillHints.newPassword);
    _expectHint(tester, 'Nhập lại mật khẩu', AutofillHints.newPassword);
    await _expectVisibilityToggle(tester, 'Mật khẩu', 'mật khẩu mới');
    await _expectVisibilityToggle(
      tester,
      'Nhập lại mật khẩu',
      'mật khẩu xác nhận',
    );
  });

  testWidgets(
      'password recovery offers autofill for email, OTP and new password',
      (tester) async {
    await _openScreen(tester, const ForgotPasswordScreen());
    const emailLabel = 'Email đã đăng ký';
    _expectHint(tester, emailLabel, AutofillHints.email);
    await tester.enterText(_field(emailLabel), 'buyer@example.test');
    await _tapText(tester, 'Gửi mã OTP');

    _expectHint(tester, 'Mã OTP (6 chữ số)', AutofillHints.oneTimeCode);
    _expectHint(tester, 'Mật khẩu mới', AutofillHints.newPassword);
    _expectHint(tester, 'Xác nhận mật khẩu mới', AutofillHints.newPassword);
    await _expectVisibilityToggle(tester, 'Mật khẩu mới', 'mật khẩu mới');
    await _expectVisibilityToggle(
      tester,
      'Xác nhận mật khẩu mới',
      'mật khẩu xác nhận',
    );
    expect(_saveRequests(tester), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('password change distinguishes current and new credentials',
      (tester) async {
    await _openScreen(tester, const ChangePasswordScreen());
    _expectHint(tester, 'Mật khẩu hiện tại', AutofillHints.password);
    _expectHint(tester, 'Mật khẩu mới', AutofillHints.newPassword);
    _expectHint(tester, 'Xác nhận mật khẩu mới', AutofillHints.newPassword);
    await _expectVisibilityToggle(
      tester,
      'Mật khẩu hiện tại',
      'mật khẩu hiện tại',
    );
    await _expectVisibilityToggle(tester, 'Mật khẩu mới', 'mật khẩu mới');
    await _expectVisibilityToggle(
      tester,
      'Xác nhận mật khẩu mới',
      'mật khẩu xác nhận',
    );
  });
}

Finder _field(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

void _expectHint(WidgetTester tester, String label, String hint) {
  final field = _field(label);
  expect(tester.widget<TextField>(field).autofillHints, contains(hint));
  final group = tester.widget<AutofillGroup>(
    find.ancestor(of: field, matching: find.byType(AutofillGroup)).first,
  );
  expect(group.onDisposeAction, AutofillContextAction.cancel);
}

Future<void> _expectVisibilityToggle(
  WidgetTester tester,
  String label,
  String spokenField,
) async {
  final field = _field(label);
  final show = find.byTooltip('Hiện $spokenField');
  final hide = find.byTooltip('Ẩn $spokenField');
  expect(tester.widget<TextField>(field).obscureText, isTrue);
  await tester.ensureVisible(show);
  await tester.tap(show);
  await tester.pumpAndSettle();
  expect(tester.widget<TextField>(field).obscureText, isFalse);
  await tester.tap(hide);
  await tester.pumpAndSettle();
  expect(tester.widget<TextField>(field).obscureText, isTrue);
  expect(show, findsOneWidget);
}

Future<void> _tapText(WidgetTester tester, String label, {Type? within}) async {
  final button =
      within == null ? find.text(label) : find.widgetWithText(within, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Iterable<MethodCall> _saveRequests(WidgetTester tester) =>
    tester.testTextInput.log.where(
      (call) =>
          call.method == 'TextInput.finishAutofillContext' &&
          call.arguments == true,
    );

Future<void> _openScreen(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authControllerProvider.overrideWith(_TestAuth.new)],
      child: MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

class _TestAuth extends AuthController {
  bool loginSucceeds = false;
  int loginAttempts = 0;

  @override
  AuthState build() => const AuthState(isInitialized: true);

  @override
  Future<bool> login({required String login, required String password}) async {
    loginAttempts++;
    return loginSucceeds;
  }

  @override
  Future<String?> forgotPassword({required String email}) async {
    return 'Đã gửi mã OTP.';
  }
}
