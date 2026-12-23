import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ocop_trust_mobile/features/traceability/data/scan_history_storage.dart';
import 'package:ocop_trust_mobile/features/traceability/presentation/qr_scanner_screen.dart';

const _testHash =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

void main() {
  testWidgets('denied camera shows Android guidance and allows manual lookup',
      (tester) async {
    final scanner = _ScannerChannel();
    final router = await _openScanner(tester, scanner);

    expect(find.text('Chưa cấp quyền truy cập camera'), findsOneWidget);
    expect(
      find.textContaining('Ứng dụng → OCOP-Trust → Quyền → Camera'),
      findsOneWidget,
    );
    expect(find.text('Chọn ảnh QR'), findsOneWidget);
    await tester.tap(find.text('Nhập mã thủ công'));
    await tester.pumpAndSettle();
    expect(find.text('Tra cứu mã băm SHA-256'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), _testHash);
    await tester.tap(find.text('Kiểm tra'));
    await tester.pumpAndSettle();
    expect(find.text('Product $_testHash'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Chưa cấp quyền truy cập camera'), findsOneWidget);
    expect(scanner.permissionRequests, 1);
  });

  testWidgets('gallery opens and scans without camera permission on iOS',
      (tester) async {
    final scanner = _ScannerChannel();
    final pickerCalls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/image_picker'),
      (call) async {
        pickerCalls.add(call);
        return '/test/qr.png';
      },
    );
    await _openScanner(tester, scanner, platform: TargetPlatform.iOS);

    expect(
      find.textContaining('Quyền riêng tư & Bảo mật → Camera'),
      findsOneWidget,
    );
    await tester.tap(find.text('Chọn ảnh QR'));
    await tester.pumpAndSettle();

    expect(pickerCalls.single.method, 'pickImage');
    expect(pickerCalls.single.arguments['source'], ImageSource.gallery.index);
    expect(scanner.analyzedPath, '/test/qr.png');
    expect(find.text('Product $_testHash'), findsOneWidget);
    expect(scanner.permissionRequests, 1);
  });

  testWidgets('rechecking the permission restores the camera after a grant',
      (tester) async {
    final scanner = _ScannerChannel();
    await _openScanner(tester, scanner);

    await tester.tap(find.text('Kiểm tra lại quyền'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa cấp quyền truy cập camera'), findsOneWidget);
    expect(scanner.permissionRequests, 2);

    scanner.permissionGranted = true;
    await tester.tap(find.text('Kiểm tra lại quyền'));
    await tester.pumpAndSettle();
    expect(scanner.cameraStarts, 1);
    expect(find.text('Chưa cấp quyền truy cập camera'), findsNothing);
    expect(find.text('Quét QR nguồn gốc'), findsOneWidget);
  });
}

Future<GoRouter> _openScanner(
  WidgetTester tester,
  _ScannerChannel scanner, {
  TargetPlatform platform = TargetPlatform.android,
}) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
    scanner.handle,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.steenbakker.mobile_scanner/scanner/event'),
    (_) async => null,
  );
  final router = GoRouter(
    initialLocation: '/scan',
    routes: [
      GoRoute(
        path: '/scan',
        builder: (_, __) => const QrScannerScreen(),
      ),
      GoRoute(
        path: '/traceability/:hash',
        builder: (_, state) => Scaffold(
          body: Text('Product ${state.pathParameters['hash']}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        scanHistoryControllerProvider.overrideWith(_TestScanHistory.new),
      ],
      child: MaterialApp.router(
        theme: ThemeData(platform: platform),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

class _ScannerChannel {
  bool permissionGranted = false;
  int permissionRequests = 0;
  int cameraStarts = 0;
  String? analyzedPath;

  Future<Object?> handle(MethodCall call) async {
    switch (call.method) {
      case 'state':
        return permissionGranted ? 1 : 2;
      case 'request':
        permissionRequests++;
        return permissionGranted;
      case 'start':
        cameraStarts++;
        return {
          'textureId': 1,
          'size': {'width': 640.0, 'height': 480.0},
        };
      case 'analyzeImage':
        analyzedPath = call.arguments['filePath'] as String?;
        return {
          'data': [
            {'rawValue': _testHash},
          ],
        };
      default:
        return null;
    }
  }
}

class _TestScanHistory extends ScanHistoryController {
  @override
  Future<List<ScanHistoryItem>> build() async => [];

  @override
  Future<void> recordScan({
    required String hash,
    required bool isBatch,
    String? title,
    String? subtitle,
    bool? verified,
  }) async {}
}
