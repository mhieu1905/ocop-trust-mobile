import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/features/chat/presentation/chat_room_screen.dart';
import 'package:ocop_trust_mobile/features/traceability/data/traceability_api.dart';
import 'package:ocop_trust_mobile/features/traceability/data/traceability_models.dart';
import 'package:ocop_trust_mobile/features/traceability/presentation/traceability_result_screen.dart';

void main() {
  testWidgets(
      'image removal exposes a label and responds at touch target edges',
      (tester) async {
    var removed = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: Center(
              child: ChatImageRemoveButton(onPressed: () => removed = true))),
    ));
    final button = find.byTooltip('Xóa ảnh đính kèm');
    expect(tester.getSize(button), const Size(48, 48));
    await tester.tapAt(tester.getBottomLeft(button) + const Offset(4, -4));
    expect(removed, isTrue);
  });

  testWidgets(
      'certificate back action has a Vietnamese label and returns to caller',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Caller'))),
      GoRoute(
          path: '/result',
          builder: (context, state) =>
              const TraceabilityResultScreen(hash: 'fixture')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        traceabilityVerificationProvider.overrideWith(
            (ref, hash) async => TraceabilityVerificationResult.fromJson({}))
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ));
    router.push('/result');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quay lại'), findsOneWidget);
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    expect(find.text('Caller'), findsOneWidget);
  });
}
