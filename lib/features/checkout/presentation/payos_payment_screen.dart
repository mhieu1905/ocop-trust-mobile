import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/surface_card.dart';
import '../data/checkout_api.dart';
import '../data/checkout_models.dart';

/// Displays VietQR payment code, manual transfer info, external PayOS link,
/// and live polling against `GET /orders/:id` until payment status becomes `PAID`.
class PayOsPaymentScreen extends ConsumerStatefulWidget {
  const PayOsPaymentScreen({super.key, required this.checkoutResult});

  final CheckoutResponseModel checkoutResult;

  @override
  ConsumerState<PayOsPaymentScreen> createState() => _PayOsPaymentScreenState();
}

class _PayOsPaymentScreenState extends ConsumerState<PayOsPaymentScreen> {
  Timer? _pollingTimer;
  bool _isPaid = false;
  bool _isChecking = false;

  String? get _primaryOrderId => widget.checkoutResult.orders.isNotEmpty
      ? widget.checkoutResult.orders.first.id
      : null;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    if (_primaryOrderId == null) {
      return;
    }
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _checkPaymentStatus(silent: true);
    });
  }

  Future<void> _checkPaymentStatus({bool silent = false}) async {
    final orderId = _primaryOrderId;
    if (orderId == null || _isPaid || _isChecking) {
      return;
    }

    if (!silent) {
      setState(() => _isChecking = true);
    }

    try {
      final order = await ref.read(checkoutApiProvider).getOrderStatus(orderId);
      if (!mounted) {
        return;
      }
      if (order.isPaid) {
        _pollingTimer?.cancel();
        await HapticFeedback.heavyImpact();
        setState(() {
          _isPaid = true;
          _isChecking = false;
        });
      } else if (!silent) {
        setState(() => _isChecking = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Hệ thống chưa ghi nhận giao dịch. Vui lòng đợi vài giây sau khi chuyển khoản.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted && !silent) {
        setState(() => _isChecking = false);
      }
    }
  }

  Future<void> _openPayOsWeb() async {
    final rawUrl = widget.checkoutResult.paymentUrl;
    if (rawUrl == null || rawUrl.isEmpty) {
      return;
    }
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể mở cổng thanh toán PayOS.')),
      );
    }
  }

  Future<void> _copyText(String label, String value) async {
    await HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã sao chép $label')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.checkoutResult;
    final info = result.paymentInfo;

    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán VietQR PayOS')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (_isPaid)
            SurfaceCard(
              color: AppColors.brandPrimaryTint,
              borderColor: AppColors.brandPrimary.withValues(alpha: 0.35),
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.brandGlow,
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 44,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Thanh toán thành công!',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandPrimaryDeep,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Hệ thống đã xác nhận số tiền ${AppFormatters.formatVnd(result.totalAmount)}. Các gian hàng OCOP đang chuẩn bị đơn của bạn.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => context.go('/orders'),
                    child: const Text('Xem đơn mua của tôi'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Về trang chủ'),
                  ),
                ],
              ),
            )
          else ...[
            SurfaceCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const StatusPill(
                    label: 'VIETQR 24/7 • PAYOS',
                    backgroundColor: AppColors.brandPrimarySoft,
                    foregroundColor: AppColors.brandPrimaryDark,
                    icon: Icons.qr_code_2_rounded,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Quét mã bằng ứng dụng Ngân hàng',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppFormatters.formatVnd(result.totalAmount),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: AppColors.brandPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (result.qrImageUrl != null &&
                      result.qrImageUrl!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.brandPrimary.withValues(alpha: 0.25),
                          width: 1.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CachedNetworkImage(
                          imageUrl: result.qrImageUrl!,
                          width: 224,
                          height: 224,
                          fit: BoxFit.contain,
                          placeholder: (_, __) => const SizedBox(
                            width: 224,
                            height: 224,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.brandPrimary,
                              ),
                            ),
                          ),
                          errorWidget: (_, __, ___) => const SizedBox(
                            width: 224,
                            height: 150,
                            child: Center(
                              child: Text(
                                'Không tải được ảnh QR, vui lòng mở link PayOS bên dưới.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCanvas,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.brandPrimary,
                          ),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Đang tự động kiểm tra giao dịch...',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (info != null) ...[
              const SizedBox(height: 14),
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Thông tin chuyển khoản thủ công',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (info.accountNumber != null &&
                        info.accountNumber!.isNotEmpty)
                      _CopyableRow(
                        label: 'Số tài khoản',
                        value: info.accountNumber!,
                        onCopy: () =>
                            _copyText('số tài khoản', info.accountNumber!),
                      ),
                    if (info.accountName != null &&
                        info.accountName!.isNotEmpty)
                      _CopyableRow(
                        label: 'Chủ tài khoản',
                        value: info.accountName!,
                      ),
                    _CopyableRow(
                      label: 'Số tiền',
                      value: AppFormatters.formatVnd(info.amount),
                      onCopy: () => _copyText('số tiền', '${info.amount}'),
                    ),
                    if (info.description != null &&
                        info.description!.isNotEmpty)
                      _CopyableRow(
                        label: 'Nội dung CK',
                        value: info.description!,
                        onCopy: () =>
                            _copyText('nội dung CK', info.description!),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _isChecking ? null : () => _checkPaymentStatus(),
              icon: _isChecking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
              label: const Text('Tôi đã chuyển khoản — Kiểm tra ngay'),
            ),
            if (result.paymentUrl != null && result.paymentUrl!.isNotEmpty) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _openPayOsWeb,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Mở trang thanh toán PayOS'),
              ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.go('/'),
              child: const Text('Thanh toán sau — Về trang chủ'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CopyableRow extends StatelessWidget {
  const _CopyableRow({
    required this.label,
    required this.value,
    this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (onCopy != null)
            Material(
              color: AppColors.brandPrimaryTint,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onCopy,
                child: const Padding(
                  padding: EdgeInsets.all(7),
                  child: Icon(
                    Icons.copy_rounded,
                    size: 16,
                    color: AppColors.brandPrimary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
