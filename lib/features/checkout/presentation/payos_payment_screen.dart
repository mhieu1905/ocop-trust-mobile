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
import '../../orders/data/orders_api.dart';
import '../data/checkout_api.dart';
import '../data/checkout_models.dart';

/// Displays VietQR payment code, manual transfer info, external PayOS link,
/// and refreshes the checkout orders until they reach a terminal payment state.
class PayOsPaymentScreen extends ConsumerStatefulWidget {
  const PayOsPaymentScreen({super.key, required this.checkoutResult});

  final CheckoutResponseModel checkoutResult;

  @override
  ConsumerState<PayOsPaymentScreen> createState() => _PayOsPaymentScreenState();
}

class _PayOsPaymentScreenState extends ConsumerState<PayOsPaymentScreen>
    with WidgetsBindingObserver {
  Timer? _pollingTimer;
  late List<CheckoutOrderSummary> _orders;
  bool _foreground = true;
  bool _isChecking = false;
  bool _spinnerVisible = false;
  bool _refreshAfterCurrentCheck = false;
  DateTime? _expiresAt;

  bool get _isPaid =>
      _orders.isNotEmpty && _orders.every((order) => order.isPaid);

  String? get _terminalMessage {
    if (_orders.any((order) => order.paymentStatus == 'REFUND_PENDING')) {
      return 'Đang hoàn tiền';
    }
    if (_orders.any((order) => order.paymentStatus == 'REFUNDED')) {
      return 'Đã hoàn tiền';
    }
    if (_orders.any(
      (order) => order.cancelledReason ==
          'Auto-cancelled due to payment expiration (PayOS)',
    )) {
      return 'Đã hết hạn thanh toán';
    }
    if (_orders.any((order) => order.orderStatus == 'CANCELLED')) {
      return 'Đơn hàng đã bị hủy';
    }
    if (_orders.any((order) => order.paymentStatus == 'FAILED')) {
      return 'Thanh toán thất bại';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _orders = widget.checkoutResult.orders;
    _updateExpiration(_orders);
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
    unawaited(_checkPaymentStatus(silent: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollingTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _startPolling();
    if (_foreground) {
      if (_isChecking) {
        _refreshAfterCurrentCheck = true;
      } else {
        unawaited(_checkPaymentStatus(silent: true));
      }
    }
  }

  void _updateExpiration(List<CheckoutOrderSummary> orders) {
    for (final order in orders) {
      final expiration = order.payOsExpiresAt;
      if (expiration != null && (_expiresAt == null || expiration.isBefore(_expiresAt!))) {
        _expiresAt = expiration;
      }
    }
  }

  bool get _hasExpired {
    final expiration = _expiresAt;
    return expiration != null && !DateTime.now().isBefore(expiration);
  }

  void _showCheckMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    if (!_foreground ||
        _orders.isEmpty ||
        _isPaid ||
        _terminalMessage != null) {
      return;
    }
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      unawaited(_checkPaymentStatus(silent: true));
    });
  }

  Future<void> _checkPaymentStatus({bool silent = false}) async {
    if (_orders.isEmpty) return;
    if (!silent && !_spinnerVisible) {
      setState(() => _spinnerVisible = true);
    }
    if (_isChecking) return;
    _isChecking = true;
    try {
      final api = ref.read(checkoutApiProvider);
      final orders = await Future.wait(
        _orders.map((order) => api.getOrderStatus(order.id)),
      );
      if (!mounted) return;
      final wasPaid = _isPaid;
      final changedOrderIds = <String>[];
      for (var index = 0; index < orders.length; index++) {
        final previous = _orders[index];
        final current = orders[index];
        if (current.paymentStatus != previous.paymentStatus ||
            current.orderStatus != previous.orderStatus) {
          changedOrderIds.add(current.id);
        }
      }
      if (changedOrderIds.isNotEmpty) {
        ref.invalidate(myOrdersProvider);
        for (final orderId in changedOrderIds) {
          ref.invalidate(orderDetailProvider(orderId));
        }
      }
      setState(() {
        _orders = orders;
        _updateExpiration(orders);
      });
      if (!wasPaid && _isPaid) unawaited(HapticFeedback.heavyImpact());
      if (_isPaid || _terminalMessage != null) {
        _pollingTimer?.cancel();
      } else if (_spinnerVisible && !_hasExpired) {
        _showCheckMessage('Hệ thống chưa ghi nhận giao dịch. Vui lòng kiểm tra lại sau.');
      }
    } catch (_) {
      if (mounted && _spinnerVisible) {
        _showCheckMessage('Chưa thể kiểm tra thanh toán. Vui lòng thử lại.');
      }
    } finally {
      _isChecking = false;
      if (mounted) {
        if (_spinnerVisible) setState(() => _spinnerVisible = false);
        if (_refreshAfterCurrentCheck) {
          _refreshAfterCurrentCheck = false;
          if (_foreground) unawaited(_checkPaymentStatus(silent: true));
        }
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
    final terminalMessage = _terminalMessage ??
        (!_isPaid && _hasExpired ? 'Đã hết hạn thanh toán' : null);

    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán VietQR PayOS')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (terminalMessage != null)
            SurfaceCard(
              child: Column(
                children: [
                  Text(
                    terminalMessage,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Xem đơn mua để kiểm tra trạng thái của từng đơn.',
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.go('/orders'),
                    child: const Text('Xem đơn mua của tôi'),
                  ),
                  TextButton(
                    onPressed:
                        _spinnerVisible ? null : () => _checkPaymentStatus(),
                    child: const Text('Kiểm tra lại trạng thái'),
                  ),
                ],
              ),
            )
          else if (_isPaid)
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
            if (_expiresAt case final expiration?)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Thanh toán trước ${AppFormatters.formatDateTime(expiration)}',
                  textAlign: TextAlign.center,
                ),
              ),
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
              onPressed: _spinnerVisible ? null : () => _checkPaymentStatus(),
              icon: _spinnerVisible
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
