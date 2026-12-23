import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../data/scan_history_storage.dart';
import '../data/traceability_api.dart';

/// Live QR scanner wired to `/traceability/:hash` and `/traceability/batch/:hash`
/// with torch toggle, gallery QR decoding, local scan history, and manual lookup.
class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final ImagePicker _imagePicker = ImagePicker();
  bool _isNavigating = false;
  bool _isAnalyzingGallery = false;
  bool _isRetryingCamera = false;
  bool _torchEnabled = false;

  bool get _isCameraPermissionDenied =>
      _scannerController.value.error?.errorCode ==
      MobileScannerErrorCode.permissionDenied;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _navigateToTarget(ParsedTraceabilityQrTarget target) async {
    if (_isNavigating) return;
    setState(() => _isNavigating = true);
    await HapticFeedback.mediumImpact();
    await ref.read(scanHistoryControllerProvider.notifier).recordScan(
          hash: target.hash,
          isBatch: target.isBatch,
        );
    if (!mounted) return;
    await _scannerController.stop();
    if (mounted) {
      await context.push(target.routePath);
    }
    if (mounted) {
      setState(() => _isNavigating = false);
      if (!_isCameraPermissionDenied) {
        await _scannerController.start();
      }
    }
  }

  Future<void> _retryCamera() async {
    if (_isRetryingCamera || _isAnalyzingGallery || _isNavigating) return;
    setState(() => _isRetryingCamera = true);
    try {
      await _scannerController.start();
    } finally {
      if (mounted) {
        setState(() => _isRetryingCamera = false);
      }
    }
  }

  Future<void> _handleBarcodeDetect(BarcodeCapture capture) async {
    if (_isNavigating || _isAnalyzingGallery) {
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

      await _navigateToTarget(target);
      return;
    }
  }

  Future<void> _scanFromGallery() async {
    if (_isNavigating || _isAnalyzingGallery) {
      return;
    }

    setState(() => _isAnalyzingGallery = true);
    try {
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      final capture = await _scannerController.analyzeImage(picked.path);
      if (!mounted) {
        return;
      }
      if (capture == null || capture.barcodes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không tìm thấy mã QR nào trong ảnh đã chọn.'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
        return;
      }

      ParsedTraceabilityQrTarget? matchedTarget;
      for (final barcode in capture.barcodes) {
        final raw = barcode.rawValue;
        if (raw == null || raw.isEmpty) {
          continue;
        }
        matchedTarget = TraceabilityApi.parseQrTarget(raw);
        if (matchedTarget != null) {
          break;
        }
      }

      if (matchedTarget == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Ảnh có mã QR nhưng không phải mã truy xuất nguồn gốc OCOP-Trust.',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
        return;
      }

      await _navigateToTarget(matchedTarget);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không thể phân tích mã QR từ ảnh này. Vui lòng thử ảnh rõ nét hơn.',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingGallery = false);
      }
    }
  }

  Future<void> _openHistorySheet() async {
    final selected = await showModalBottomSheet<ScanHistoryItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final historyAsync = ref.watch(scanHistoryControllerProvider);
            final items = historyAsync.valueOrNull ?? const <ScanHistoryItem>[];

            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.65,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 10, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Lịch sử quét tem OCOP',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (items.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(scanHistoryControllerProvider.notifier)
                                  .clearAll();
                            },
                            child: const Text(
                              'Xóa tất cả',
                              style: TextStyle(color: AppColors.statusDanger),
                            ),
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: historyAsync.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(),
                      ),
                      error: (_, __) => const Center(
                        child: Text(
                          'Không thể tải lịch sử quét.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                      data: (historyItems) {
                        if (historyItems.isEmpty) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_scanner_rounded,
                                    size: 42,
                                    color: AppColors.textSecondary,
                                  ),
                                  SizedBox(height: 10),
                                  Text(
                                    'Chưa có lịch sử quét nào',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Các tem sản phẩm và lô sản xuất OCOP bạn đã kiểm tra sẽ được lưu tại đây.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: historyItems.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1, indent: 68),
                          itemBuilder: (context, index) {
                            final item = historyItems[index];
                            final isVerified = item.verified;
                            return ListTile(
                              leading: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: isVerified == false
                                      ? AppColors.statusDangerSoft
                                      : AppColors.brandPrimarySoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  item.isBatch
                                      ? Icons.inventory_2_outlined
                                      : Icons.verified_outlined,
                                  color: isVerified == false
                                      ? AppColors.statusDanger
                                      : AppColors.brandPrimary,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                (item.title != null && item.title!.isNotEmpty)
                                    ? item.title!
                                    : (item.isBatch
                                        ? 'Lô sản xuất OCOP'
                                        : 'Hồ sơ sản phẩm OCOP'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                '${item.subtitle != null && item.subtitle!.isNotEmpty ? '${item.subtitle!} • ' : ''}${item.shortHash} • ${AppFormatters.formatDate(item.scannedAt)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: 'Xóa mục này',
                                onPressed: () => ref
                                    .read(scanHistoryControllerProvider.notifier)
                                    .removeItem(item),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              onTap: () => Navigator.of(sheetContext).pop(item),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (selected != null && mounted) {
      await _navigateToTarget(
        ParsedTraceabilityQrTarget(
          hash: selected.hash,
          isBatch: selected.isBatch,
        ),
      );
    }
  }

  Future<void> _openManualLookupDialog() async {
    final formKey = GlobalKey<FormState>();
    bool isBatchLookup = false;
    String? enteredCode;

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
                      onSaved: (value) => enteredCode = value,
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
                      formKey.currentState!.save();
                      Navigator.of(context).pop(
                        TraceabilityApi.parseQrTarget(
                          enteredCode!,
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

    if (enteredTarget != null && mounted) {
      await _navigateToTarget(enteredTarget);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final historyCount =
        ref.watch(scanHistoryControllerProvider).valueOrNull?.length ?? 0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: ValueListenableBuilder<MobileScannerState>(
        valueListenable: _scannerController,
        child: _buildScannerSurface(topPadding, historyCount),
        builder: (context, _, scannerSurface) {
          final denied = _isCameraPermissionDenied;
          return IndexedStack(
            sizing: StackFit.expand,
            index: denied ? 1 : 0,
            children: [
              TickerMode(enabled: !denied, child: scannerSurface!),
              if (denied) _buildPermissionDeniedView(context),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPermissionDeniedView(BuildContext context) {
    final instructions = Theme.of(context).platform == TargetPlatform.iOS
        ? 'Vào Cài đặt → Quyền riêng tư & Bảo mật → Camera, '
            'rồi bật quyền cho OCOP-Trust.'
        : 'Vào Cài đặt → Ứng dụng → OCOP-Trust → Quyền → Camera, '
            'rồi chọn Cho phép khi dùng ứng dụng.';
    final busy = _isRetryingCamera || _isAnalyzingGallery || _isNavigating;

    return ColoredBox(
      color: AppColors.surfaceCanvas,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.no_photography_outlined,
                    color: AppColors.brandPrimary,
                    size: 40,
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      'Chưa cấp quyền truy cập camera',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$instructions Sau đó quay lại và chọn Kiểm tra lại quyền.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: busy ? null : _scanFromGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      _isAnalyzingGallery ? 'Đang quét ảnh…' : 'Chọn ảnh QR',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: busy ? null : _openManualLookupDialog,
                    icon: const Icon(Icons.keyboard_alt_outlined),
                    label: const Text('Nhập mã thủ công'),
                  ),
                  TextButton(
                    onPressed: busy ? null : _retryCamera,
                    child: Text(
                      _isRetryingCamera
                          ? 'Đang kiểm tra quyền…'
                          : 'Kiểm tra lại quyền',
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : _openHistorySheet,
                    child: const Text('Lịch sử quét'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScannerSurface(double topPadding, int historyCount) {
    return Stack(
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
                icon: Icons.history_rounded,
                tooltip: 'Lịch sử quét ($historyCount)',
                badgeCount: historyCount,
                onTap: _openHistorySheet,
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
              color: const Color(0xFF0F172A).withValues(alpha: 0.84),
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.32),
                          ),
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed:
                            _isAnalyzingGallery ? null : _scanFromGallery,
                        icon: _isAnalyzingGallery
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.photo_library_outlined,
                                size: 18,
                              ),
                        label: Text(
                          _isAnalyzingGallery ? 'Đang quét...' : 'Chọn ảnh QR',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.32),
                          ),
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: _openManualLookupDialog,
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: const Text('Nhập SHA-256'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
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
          if (badgeCount > 0)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.brandGold,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeCount > 9 ? '9+' : '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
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
