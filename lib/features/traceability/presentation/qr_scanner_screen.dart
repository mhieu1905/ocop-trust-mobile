import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../app/theme/app_colors.dart';
import '../data/traceability_api.dart';

/// Live QR scanner wired to `/traceability/:hash` and `/traceability/batch/:hash`
/// with torch toggle, corner viewfinder overlay, and manual SHA-256 lookup.
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _isNavigating = false;
  bool _torchEnabled = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _handleBarcodeDetect(BarcodeCapture capture) async {
    if (_isNavigating) {
      return;
    }

    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) {
        continue;
      }

      final target = TraceabilityApi.parseQrTarget(raw);
      if (target == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Mã QR này không chứa mã băm truy xuất SHA-256 hợp lệ của OCOP-Trust.',
              ),
            ),
          );
        }
        return;
      }

      await HapticFeedback.mediumImpact();
      setState(() => _isNavigating = true);
      await _scannerController.stop();
      if (mounted) {
        await context.push(target.routePath);
      }
      if (mounted) {
        setState(() => _isNavigating = false);
        await _scannerController.start();
      }
      return;
    }
  }

  Future<void> _openManualLookupDialog() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isBatchLookup = false;

    final enteredTarget = await showDialog<ParsedTraceabilityQrTarget>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Tra cứu mã băm SHA-256'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            selected: !isBatchLookup,
                            label: const Text('Hồ sơ sản phẩm'),
                            onSelected: (_) =>
                                setDialogState(() => isBatchLookup = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            selected: isBatchLookup,
                            label: const Text('Lô sản xuất'),
                            onSelected: (_) =>
                                setDialogState(() => isBatchLookup = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: controller,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText:
                            'Dán mã SHA-256 (64 ký tự) hoặc link QR OCOP-Trust',
                      ),
                      validator: (value) {
                        if (value == null ||
                            TraceabilityApi.parseQrTarget(
                                  value,
                                  defaultIsBatch: isBatchLookup,
                                ) ==
                                null) {
                          return 'Mã băm SHA-256 không hợp lệ (cần đủ 64 ký tự hex)';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Hủy'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.of(context).pop(
                        TraceabilityApi.parseQrTarget(
                          controller.text,
                          defaultIsBatch: isBatchLookup,
                        ),
                      );
                    }
                  },
                  child: const Text('Kiểm tra'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    if (enteredTarget != null && mounted) {
      await context.push(enteredTarget.routePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _handleBarcodeDetect,
          ),
          const _ScannerOverlay(),
          Positioned(
            top: topPadding + 10,
            left: 16,
            right: 16,
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quét QR nguồn gốc',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Xác thực sản phẩm & lô sản xuất OCOP chuẩn Blockchain v2',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                _OverlayIconButton(
                  icon: _torchEnabled
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  active: _torchEnabled,
                  tooltip: 'Bật/tắt đèn flash',
                  onTap: () async {
                    await _scannerController.toggleTorch();
                    if (mounted) {
                      setState(() => _torchEnabled = !_torchEnabled);
                    }
                  },
                ),
                const SizedBox(width: 8),
                _OverlayIconButton(
                  icon: Icons.keyboard_alt_outlined,
                  tooltip: 'Nhập mã thủ công',
                  onTap: _openManualLookupDialog,
                ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        size: 16,
                        color: AppColors.brandPrimaryLight,
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Hỗ trợ cả Tem QR Sản phẩm & Tem QR Lô sản xuất dán hộp',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                        minimumSize: const Size.fromHeight(42),
                      ),
                      onPressed: _openManualLookupDialog,
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text('Hoặc nhập mã SHA-256 thủ công'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? AppColors.brandPrimary
            : Colors.black.withValues(alpha: 0.48),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.2),
              ),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}

class _ScannerOverlay extends StatelessWidget {
  const _ScannerOverlay();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ScannerOverlayPainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const frameSize = 252.0;
    const cornerRadius = 24.0;
    const cornerLength = 34.0;

    final left = (size.width - frameSize) / 2;
    final top = (size.height - frameSize) / 2 - 20;
    final frameRect = Rect.fromLTWH(left, top, frameSize, frameSize);
    final rrect = RRect.fromRectAndRadius(
      frameRect,
      const Radius.circular(cornerRadius),
    );

    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()..addRRect(rrect);
    final overlayPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );

    canvas.drawPath(
      overlayPath,
      Paint()..color = Colors.black.withValues(alpha: 0.56),
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final cornerPaint = Paint()
      ..color = AppColors.brandPrimaryLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(
      Path()
        ..moveTo(left, top + cornerLength)
        ..lineTo(left, top + cornerRadius)
        ..quadraticBezierTo(left, top, left + cornerRadius, top)
        ..lineTo(left + cornerLength, top),
      cornerPaint,
    );

    final right = left + frameSize;
    canvas.drawPath(
      Path()
        ..moveTo(right - cornerLength, top)
        ..lineTo(right - cornerRadius, top)
        ..quadraticBezierTo(right, top, right, top + cornerRadius)
        ..lineTo(right, top + cornerLength),
      cornerPaint,
    );

    final bottom = top + frameSize;
    canvas.drawPath(
      Path()
        ..moveTo(left, bottom - cornerLength)
        ..lineTo(left, bottom - cornerRadius)
        ..quadraticBezierTo(left, bottom, left + cornerRadius, bottom)
        ..lineTo(left + cornerLength, bottom),
      cornerPaint,
    );

    canvas.drawPath(
      Path()
        ..moveTo(right - cornerLength, bottom)
        ..lineTo(right - cornerRadius, bottom)
        ..quadraticBezierTo(right, bottom, right, bottom - cornerRadius)
        ..lineTo(right, bottom - cornerLength),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
