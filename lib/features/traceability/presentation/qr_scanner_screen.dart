import 'package:flutter/material.dart';
import '../../../shared/widgets/state_views.dart';

/// QR scanner shell ready for `mobile_scanner` camera integration and `GET /traceability/verify/:hash`.
class QrScannerScreen extends StatelessWidget {
  const QrScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quét QR truy xuất nguồn gốc')),
      body: const EmptyStateView(
        icon: Icons.qr_code_scanner_rounded,
        title: 'Xác thực nguồn gốc SHA-256',
        subtitle:
            'Sẵn sàng tích hợp camera mobile_scanner để quét mã QR bao bì và gọi GET /traceability/verify/:hash.',
      ),
    );
  }
}
