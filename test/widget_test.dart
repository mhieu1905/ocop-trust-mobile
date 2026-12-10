import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/app.dart';

void main() {
  testWidgets('OCOP-Trust mobile app renders home shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: OcopTrustApp()));
    await tester.pump();

    expect(find.text('OCOP-Trust'), findsOneWidget);
    expect(find.text('Quét QR'), findsOneWidget);
  });
}
