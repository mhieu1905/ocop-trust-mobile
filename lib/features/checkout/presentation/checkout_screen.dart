import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../account/data/address_api.dart';
import '../../account/data/address_models.dart';
import '../../account/presentation/widgets/address_form_sheet.dart';
import '../../cart/data/cart_models.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../orders/data/orders_api.dart';
import '../data/checkout_api.dart';
import '../data/checkout_models.dart';
import '../data/voucher_api.dart';
import '../data/voucher_models.dart';

/// Multi-vendor checkout screen connected to `GET /me/addresses`,
/// `POST /orders/preview-shipping`, `GET /vouchers/available`,
/// `POST /vouchers/preview`, and `POST /orders/checkout`.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key, this.cartItemIds});

  final List<String>? cartItemIds;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _noteController = TextEditingController();
  final _voucherController = TextEditingController();

  String? _selectedAddressId;
  String _paymentMethod = 'PAYOS';
  final Map<String, String> _shopShippingServices = <String, String>{};
  ShippingPreviewResponse? _shippingPreview;
  int _shippingRequestId = 0;
  bool _isLoadingPreview = false;
  String? _previewError;

  VoucherPreviewResultModel? _appliedVoucher;
  bool _isEvaluatingVoucher = false;
  String? _voucherError;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    _voucherController.dispose();
    super.dispose();
  }

  List<String>? get _effectiveCartItemIds {
    final ids = widget.cartItemIds;
    if (ids == null || ids.isEmpty) {
      return null;
    }
    return ids;
  }

  CartModel _resolveActiveCart(CartModel fullCart) {
    final ids = _effectiveCartItemIds;
    if (ids == null) {
      return fullCart;
    }
    return fullCart.subsetByItemIds(ids.toSet());
  }

  Future<void> _loadShippingPreview(
    String addressId, {
    required CartModel currentCart,
  }) async {
    if (_isSubmitting) return;
    final requestId = ++_shippingRequestId;
    setState(() {
      if (_selectedAddressId != addressId) {
        _shopShippingServices.clear();
      }
      _selectedAddressId = addressId;
      _shippingPreview = null;
      _isLoadingPreview = true;
      _previewError = null;
      _isEvaluatingVoucher = false;
    });
    try {
      final preview = await ref.read(checkoutApiProvider).previewShipping(
            addressId: addressId,
            paymentMethod: _paymentMethod,
            shopShippingServices: _shopShippingServices.isEmpty
                ? null
                : Map<String, String>.from(_shopShippingServices),
            cartItemIds: _effectiveCartItemIds,
          );
      if (!mounted || requestId != _shippingRequestId) return;
      final quotedGroups =
          preview.shops.map((group) => group.effectiveGroupKey).toSet();
      final expectedGroups = {
        for (final group in currentCart.shopGroups)
          for (final item in group.items)
            '${group.shopId}:${item.isPreOrder ? 'preorder' : 'standard'}',
      };
      if (preview.shops.length != expectedGroups.length ||
          !quotedGroups.containsAll(expectedGroups) ||
          !preview.totalShippingFee.isFinite ||
          preview.totalShippingFee < 0 ||
          preview.shops.any(
            (group) =>
                group.selectedServiceCode.trim().isEmpty ||
                !group.shippingFee.isFinite ||
                group.shippingFee < 0,
          )) {
        throw const ApiException(
          message: 'Chưa có báo giá vận chuyển đầy đủ cho đơn hàng.',
        );
      }
      setState(() {
        _shippingPreview = preview;
        _shopShippingServices
          ..clear()
          ..addEntries(
            preview.shops.map(
              (group) => MapEntry(
                group.effectiveGroupKey,
                group.selectedServiceCode,
              ),
            ),
          );
        _isLoadingPreview = false;
      });
      if (_appliedVoucher != null) {
        await _applyVoucherCode(
          _appliedVoucher!.code,
          cart: currentCart,
          silentSuccess: true,
        );
      }
    } on ApiException catch (error) {
      if (!mounted || requestId != _shippingRequestId) {
        return;
      }
      setState(() {
        _previewError = error.message;
        _isLoadingPreview = false;
      });
    } catch (_) {
      if (!mounted || requestId != _shippingRequestId) {
        return;
      }
      setState(() {
        _previewError = 'Không thể ước tính phí vận chuyển lúc này.';
        _isLoadingPreview = false;
      });
    }
  }

  Future<void> _applyVoucherCode(
    String rawCode, {
    required CartModel cart,
    String? preferredShopId,
    bool silentSuccess = false,
  }) async {
    final shippingPreview = _shippingPreview;
    if (shippingPreview == null || _isEvaluatingVoucher) return;
    final requestId = _shippingRequestId;
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty || cart.shopGroups.isEmpty) {
      setState(() {
        _appliedVoucher = null;
        _voucherError = null;
      });
      return;
    }

    setState(() {
      _isEvaluatingVoucher = true;
      _voucherError = null;
    });

    final candidateShops = <ShopCartGroupModel>[
      if (preferredShopId != null && preferredShopId.isNotEmpty)
        ...cart.shopGroups.where((g) => g.shopId == preferredShopId),
      ...cart.shopGroups.where((g) => g.shopId != preferredShopId),
    ];

    ApiException? lastApiError;
    for (final group in candidateShops) {
      final shopShipping =
          shippingPreview.shops.where((s) => s.shopId == group.shopId).toList();
      final fee = shopShipping.isNotEmpty
          ? shopShipping.first.shippingFee
          : shippingPreview.totalShippingFee;

      try {
        final preview = await ref.read(voucherApiProvider).previewVoucher(
              code: code,
              shopId: group.shopId,
              subtotal: group.shopTotal,
              shippingFee: fee,
            );
        if (!mounted || requestId != _shippingRequestId) {
          return;
        }
        _voucherController.text = preview.code;
        setState(() {
          _appliedVoucher = preview;
          _isEvaluatingVoucher = false;
          _voucherError = null;
        });
        if (!silentSuccess) {
          await HapticFeedback.lightImpact();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Đã áp dụng mã ${preview.code}: giảm ${AppFormatters.formatVnd(preview.totalDiscountAmount)}',
                ),
              ),
            );
          }
        }
        return;
      } on ApiException catch (err) {
        lastApiError = err;
      } catch (_) {}
      if (!mounted || requestId != _shippingRequestId) return;
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _appliedVoucher = null;
      _isEvaluatingVoucher = false;
      _voucherError = lastApiError?.message ??
          'Mã giảm giá không hợp lệ hoặc chưa đủ điều kiện.';
    });
  }

  Future<void> _openVoucherPickerSheet(CartModel cart) async {
    final shopIds = cart.shopGroups.map((g) => g.shopId).toList();
    final selected = await showModalBottomSheet<VoucherModel>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.68,
          minChildSize: 0.45,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return _VoucherPickerSheetContent(
              shopIds: shopIds,
              cart: cart,
              selectedCode: _appliedVoucher?.code,
              scrollController: scrollController,
            );
          },
        );
      },
    );

    if (selected != null && mounted) {
      await _applyVoucherCode(
        selected.code,
        cart: cart,
        preferredShopId: selected.shopId,
      );
    }
  }

  Future<void> _openQuickAddAddressDialog(CartModel cart) async {
    final created = await showAddressFormSheet(
      context,
      defaultChecked: true,
    );

    if (created != null && mounted) {
      ref.invalidate(addressesProvider);
      await _loadShippingPreview(created.id, currentCart: cart);
    }
  }

  Future<void> _submitCheckout(String addressId) async {
    if (!_canSubmitCheckout(addressId)) return;
    setState(() => _isSubmitting = true);
    unawaited(HapticFeedback.mediumImpact());
    try {
      final chosenCode =
          _appliedVoucher?.code ?? _voucherController.text.trim();
      final result = await ref.read(checkoutApiProvider).checkout(
            addressId: addressId,
            paymentMethod: _paymentMethod,
            buyerNote: _noteController.text,
            voucherCode: chosenCode.isNotEmpty ? chosenCode : null,
            shopShippingServices: _shopShippingServices.isEmpty
                ? null
                : Map<String, String>.from(_shopShippingServices),
            cartItemIds: _effectiveCartItemIds,
          );

      ref.invalidate(cartControllerProvider);
      ref.invalidate(myOrdersProvider);

      if (!mounted) {
        return;
      }

      if (result.paymentMethod.toUpperCase() == 'PAYOS') {
        context.pushReplacement('/checkout/payos', extra: result);
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.brandPrimary),
              SizedBox(width: 8),
              Expanded(child: Text('Đặt hàng thành công')),
            ],
          ),
          content: Text(
            'Đã tạo ${result.orders.length} đơn hàng với tổng thanh toán ${AppFormatters.formatVnd(result.totalAmount)}. Bạn sẽ thanh toán khi nhận hàng (COD).',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                context.go('/');
              },
              child: const Text('Về trang chủ'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (result.orders.length == 1) {
                  context.go('/orders/${result.orders.first.id}');
                } else {
                  context.go('/orders');
                }
              },
              child: const Text('Xem đơn hàng'),
            ),
          ],
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể hoàn tất đặt hàng. Vui lòng thử lại.'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  bool _canSubmitCheckout(String? addressId) =>
      addressId != null &&
      addressId == _selectedAddressId &&
      _shippingPreview != null &&
      !_isEvaluatingVoucher &&
      !_isSubmitting;

  @override
  Widget build(BuildContext context) {
    final cartAsync = ref.watch(cartControllerProvider);
    final addressesAsync = ref.watch(addressesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán đơn hàng')),
      body: cartAsync.when(
        loading: () =>
            const LoadingStateView(message: 'Đang chuẩn bị đơn hàng...'),
        error: (error, _) => ErrorStateView(
          message: error is ApiException
              ? error.message
              : 'Không thể tải thông tin giỏ hàng.',
          onRetry: () => ref.read(cartControllerProvider.notifier).refresh(),
        ),
        data: (fullCart) {
          final cart = _resolveActiveCart(fullCart);
          if (cart.isEmpty) {
            return EmptyStateView(
              icon: Icons.shopping_bag_outlined,
              title: 'Không có sản phẩm để thanh toán',
              subtitle:
                  'Vui lòng chọn ít nhất một sản phẩm từ giỏ hàng để tiếp tục.',
              actionLabel: 'Khám phá nông sản',
              onAction: () => context.go('/catalog'),
            );
          }

          return addressesAsync.when(
            loading: () =>
                const LoadingStateView(message: 'Đang tải sổ địa chỉ...'),
            error: (error, _) => ErrorStateView(
              message: error is ApiException
                  ? error.message
                  : 'Không thể tải sổ địa chỉ giao hàng.',
              onRetry: () => ref.invalidate(addressesProvider),
            ),
            data: (addresses) {
              UserAddressModel? selectedAddress;
              if (addresses.isNotEmpty) {
                selectedAddress = addresses.firstWhere(
                  (a) => a.id == _selectedAddressId,
                  orElse: () => addresses.firstWhere(
                    (a) => a.isDefault,
                    orElse: () => addresses.first,
                  ),
                );
                if (_selectedAddressId != selectedAddress.id) {
                  final resolvedId = selectedAddress.id;
                  final previousId = _selectedAddressId;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _selectedAddressId == previousId) {
                      _loadShippingPreview(resolvedId, currentCart: cart);
                    }
                  });
                }
              }

              final shippingPreview = selectedAddress?.id == _selectedAddressId
                  ? _shippingPreview
                  : null;
              final shippingFee = shippingPreview?.totalShippingFee;
              final productDiscount =
                  _appliedVoucher?.productDiscountAmount ?? 0;
              final shippingDiscount =
                  _appliedVoucher?.shippingDiscountAmount ?? 0;
              final grandTotal = shippingFee == null || _isEvaluatingVoucher
                  ? null
                  : (cart.totalAmount +
                          shippingFee -
                          productDiscount -
                          shippingDiscount)
                      .clamp(0, double.infinity);

              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        // 1. Delivery Address
                        SurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const _CardSectionIcon(
                                    icon: Icons.location_on_outlined,
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      'Địa chỉ nhận hàng',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () =>
                                        _openQuickAddAddressDialog(cart),
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Thêm mới'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (addresses.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8),
                                  child: Text(
                                    'Bạn chưa có địa chỉ giao hàng. Vui lòng bấm "Thêm mới" để tiếp tục.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                              else
                                ...addresses.map((address) {
                                  final isSelected =
                                      selectedAddress?.id == address.id;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _SelectableOptionCard(
                                      selected: isSelected,
                                      title:
                                          '${address.recipientName} • ${address.phone}',
                                      subtitle: address.fullAddress,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        _loadShippingPreview(
                                          address.id,
                                          currentCart: cart,
                                        );
                                      },
                                    ),
                                  );
                                }),
                            ],
                          ),
                        ),
                        // 2. Per-shop ViettelPost shipping options & origin
                        if (shippingPreview != null) ...[
                          const SizedBox(height: 14),
                          SurfaceCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    _CardSectionIcon(
                                      icon: Icons.local_shipping_outlined,
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Đơn vị vận chuyển ViettelPost',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ...shippingPreview.shops.map((shopShip) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceCanvas,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: AppColors.borderSubtle,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.storefront_rounded,
                                                size: 16,
                                                color: AppColors.brandPrimary,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  shopShip.shopName.isNotEmpty
                                                      ? shopShip.shopName
                                                      : 'Gian hàng OCOP',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13.5,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                AppFormatters.formatVnd(
                                                  shopShip.shippingFee,
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5,
                                                  color: AppColors.brandPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (shopShip.isPreOrder) ...[
                                            const SizedBox(height: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.brandGoldSoft,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: AppColors.brandGold,
                                                ),
                                              ),
                                              child: Text(
                                                shopShip.expectedShipDate !=
                                                        null
                                                    ? 'Đơn đặt trước • Dự kiến gửi ${shopShip.expectedShipDate} (${shopShip.preOrderLeadDays ?? 2} ngày)'
                                                    : 'Đơn đặt trước • Chuẩn bị ${shopShip.preOrderLeadDays ?? 2} ngày',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppColors.brandGoldDark,
                                                ),
                                              ),
                                            ),
                                          ],
                                          if (shopShip.originLabel != null) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              'Gửi từ: ${shopShip.originLabel}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                          if (shopShip.availableServices
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: shopShip
                                                  .availableServices
                                                  .map((option) {
                                                final label =
                                                    _ShippingOptionLabel(
                                                  option: option,
                                                );
                                                if (shopShip.availableServices
                                                        .length ==
                                                    1) {
                                                  return Chip(label: label);
                                                }
                                                return ChoiceChip(
                                                  selected: option
                                                          .serviceCode ==
                                                      shopShip
                                                          .selectedServiceCode,
                                                  label: label,
                                                  onSelected: (_) {
                                                    if (selectedAddress ==
                                                            null ||
                                                        _isSubmitting) {
                                                      return;
                                                    }
                                                    setState(() {
                                                      _shopShippingServices[shopShip
                                                              .effectiveGroupKey] =
                                                          option.serviceCode;
                                                    });
                                                    _loadShippingPreview(
                                                      selectedAddress.id,
                                                      currentCart: cart,
                                                    );
                                                  },
                                                );
                                              }).toList(),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        // 3. Payment Method
                        SurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  _CardSectionIcon(
                                    icon: Icons.account_balance_wallet_outlined,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Phương thức thanh toán',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _SelectableOptionCard(
                                selected: _paymentMethod == 'PAYOS',
                                title: 'Chuyển khoản VietQR PayOS',
                                subtitle:
                                    'Quét mã QR ngân hàng 24/7, tự động xác nhận đơn tức thì',
                                badgeText: 'Khuyên dùng',
                                onTap: () {
                                  if (_isSubmitting) return;
                                  HapticFeedback.selectionClick();
                                  setState(() => _paymentMethod = 'PAYOS');
                                  if (selectedAddress != null) {
                                    _loadShippingPreview(
                                      selectedAddress.id,
                                      currentCart: cart,
                                    );
                                  }
                                },
                              ),
                              const SizedBox(height: 8),
                              _SelectableOptionCard(
                                selected: _paymentMethod == 'COD',
                                title: 'Thanh toán khi nhận hàng (COD)',
                                subtitle:
                                    'Trả tiền mặt trực tiếp cho nhân viên giao hàng',
                                onTap: () {
                                  if (_isSubmitting) return;
                                  HapticFeedback.selectionClick();
                                  setState(() => _paymentMethod = 'COD');
                                  if (selectedAddress != null) {
                                    _loadShippingPreview(
                                      selectedAddress.id,
                                      currentCart: cart,
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // 4. Kho Voucher & Note
                        SurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const _CardSectionIcon(
                                    icon: Icons.confirmation_number_outlined,
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      'Voucher OCOP & Ghi chú',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: shippingPreview == null ||
                                            _isEvaluatingVoucher
                                        ? null
                                        : () => _openVoucherPickerSheet(cart),
                                    icon: const Icon(
                                      Icons.local_offer_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Chọn từ Kho'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _voucherController,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      decoration: const InputDecoration(
                                        labelText: 'Nhập hoặc chọn mã giảm giá',
                                        hintText: 'VD: OCOP10',
                                        prefixIcon: Icon(
                                          Icons.confirmation_num_outlined,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 50,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size(92, 50),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                      ),
                                      onPressed: shippingPreview == null ||
                                              _isEvaluatingVoucher
                                          ? null
                                          : () => _applyVoucherCode(
                                                _voucherController.text,
                                                cart: cart,
                                              ),
                                      child: _isEvaluatingVoucher
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text('Áp dụng'),
                                    ),
                                  ),
                                ],
                              ),
                              if (grandTotal != null &&
                                  _appliedVoucher != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.brandPrimaryTint,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.brandPrimary
                                          .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
                                        color: AppColors.brandPrimary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Mã ${_appliedVoucher!.code}: Giảm ${AppFormatters.formatVnd(_appliedVoucher!.totalDiscountAmount)}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.brandPrimaryDark,
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () {
                                          _voucherController.clear();
                                          setState(() {
                                            _appliedVoucher = null;
                                            _voucherError = null;
                                          });
                                        },
                                        child: const Text(
                                          'Gỡ',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.statusDanger,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (_voucherError != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _voucherError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.statusDanger,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              TextField(
                                controller: _noteController,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Ghi chú cho gian hàng',
                                  hintText: 'VD: Giao giờ hành chính...',
                                  prefixIcon: Icon(Icons.note_alt_outlined),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // 5. Payment Summary
                        SurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  _CardSectionIcon(
                                    icon: Icons.receipt_long_outlined,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Chi tiết thanh toán',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _SummaryRow(
                                label:
                                    'Tiền hàng (${cart.totalQuantity} sản phẩm)',
                                value: AppFormatters.formatVnd(
                                  cart.totalAmount,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _SummaryRow(
                                label: 'Phí vận chuyển ViettelPost',
                                value: _isLoadingPreview
                                    ? 'Đang tính...'
                                    : shippingFee == null
                                        ? 'Chưa có báo giá'
                                        : AppFormatters.formatVnd(shippingFee),
                              ),
                              if (grandTotal != null &&
                                  productDiscount > 0) ...[
                                const SizedBox(height: 8),
                                _SummaryRow(
                                  label: 'Voucher giảm tiền hàng',
                                  value:
                                      '-${AppFormatters.formatVnd(productDiscount)}',
                                  valueColor: AppColors.brandPrimary,
                                ),
                              ],
                              if (grandTotal != null &&
                                  shippingDiscount > 0) ...[
                                const SizedBox(height: 8),
                                _SummaryRow(
                                  label: 'Voucher giảm phí vận chuyển',
                                  value:
                                      '-${AppFormatters.formatVnd(shippingDiscount)}',
                                  valueColor: AppColors.brandPrimary,
                                ),
                              ],
                              if (_previewError != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _previewError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.statusDanger,
                                  ),
                                ),
                                if (selectedAddress != null)
                                  TextButton(
                                    onPressed: () => _loadShippingPreview(
                                      selectedAddress!.id,
                                      currentCart: cart,
                                    ),
                                    child: const Text('Thử lại'),
                                  ),
                              ],
                              const Divider(height: 22),
                              _SummaryRow(
                                label: 'Tổng thanh toán',
                                value: grandTotal == null
                                    ? 'Chưa xác định'
                                    : AppFormatters.formatVnd(grandTotal),
                                isBold: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      border: const Border(
                        top: BorderSide(color: AppColors.borderSubtle),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.shadowMedium,
                          blurRadius: 18,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: ElevatedButton(
                          onPressed: _canSubmitCheckout(selectedAddress?.id)
                              ? () => _submitCheckout(selectedAddress!.id)
                              : null,
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  [
                                    _paymentMethod == 'PAYOS'
                                        ? 'Đặt hàng & Tạo mã VietQR'
                                        : 'Xác nhận đặt hàng',
                                    if (grandTotal != null)
                                      '(${AppFormatters.formatVnd(grandTotal)})',
                                  ].join(' '),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _VoucherPickerSheetContent extends ConsumerStatefulWidget {
  const _VoucherPickerSheetContent({
    required this.shopIds,
    required this.cart,
    required this.scrollController,
    this.selectedCode,
  });

  final List<String> shopIds;
  final CartModel cart;
  final String? selectedCode;
  final ScrollController scrollController;

  @override
  ConsumerState<_VoucherPickerSheetContent> createState() =>
      _VoucherPickerSheetContentState();
}

class _VoucherPickerSheetContentState
    extends ConsumerState<_VoucherPickerSheetContent> {
  late Future<List<VoucherModel>> _vouchersFuture;

  @override
  void initState() {
    super.initState();
    _vouchersFuture = ref
        .read(voucherApiProvider)
        .getAvailableVouchersForShops(widget.shopIds);
  }

  bool _isEligibleForCart(VoucherModel voucher) {
    if (voucher.shopId != null && voucher.shopId!.isNotEmpty) {
      final matching = widget.cart.shopGroups
          .where((g) => g.shopId == voucher.shopId)
          .toList();
      if (matching.isEmpty) {
        return false;
      }
      return matching.first.shopTotal >= voucher.minOrderValue;
    }
    return widget.cart.shopGroups
        .any((g) => g.shopTotal >= voucher.minOrderValue);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_offer_rounded,
                color: AppColors.brandPrimary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Kho Voucher OCOP-Trust',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const Divider(height: 16),
          Expanded(
            child: FutureBuilder<List<VoucherModel>>(
              future: _vouchersFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingStateView(
                    message: 'Đang tìm mã giảm giá khả dụng...',
                  );
                }
                if (snapshot.hasError) {
                  return ErrorStateView(
                    message: 'Không thể tải danh sách voucher lúc này.',
                    onRetry: () {
                      setState(() {
                        _vouchersFuture = ref
                            .read(voucherApiProvider)
                            .getAvailableVouchersForShops(widget.shopIds);
                      });
                    },
                  );
                }

                final vouchers = snapshot.data ?? const <VoucherModel>[];
                if (vouchers.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.confirmation_number_outlined,
                    title: 'Hiện chưa có voucher khuyến mãi',
                    subtitle:
                        'Bạn vẫn có thể nhập trực tiếp mã ưu đãi riêng nếu có.',
                  );
                }

                return ListView.separated(
                  controller: widget.scrollController,
                  itemCount: vouchers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final voucher = vouchers[index];
                    final eligible = _isEligibleForCart(voucher);
                    final isSelected = widget.selectedCode?.toUpperCase() ==
                        voucher.code.toUpperCase();

                    return SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      color: !eligible
                          ? AppColors.surfaceMuted
                          : isSelected
                              ? AppColors.brandPrimaryTint
                              : AppColors.surfaceCard,
                      borderColor: isSelected
                          ? AppColors.brandPrimary
                          : AppColors.borderSubtle,
                      onTap: eligible
                          ? () => Navigator.of(context).pop(voucher)
                          : null,
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: voucher.isShippingVoucher
                                  ? AppColors.statusInfoSoft
                                  : AppColors.brandGoldSoft,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              voucher.isShippingVoucher
                                  ? Icons.local_shipping_rounded
                                  : Icons.workspace_premium_rounded,
                              color: voucher.isShippingVoucher
                                  ? AppColors.statusInfo
                                  : AppColors.brandGoldDark,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    StatusPill(
                                      label: voucher.badgeLabel,
                                      backgroundColor: voucher.isShippingVoucher
                                          ? AppColors.statusInfoSoft
                                          : AppColors.brandPrimarySoft,
                                      foregroundColor: voucher.isShippingVoucher
                                          ? AppColors.statusInfo
                                          : AppColors.brandPrimaryDark,
                                    ),
                                    Text(
                                      voucher.code,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  voucher.discountSummary,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Đơn tối thiểu ${AppFormatters.formatVnd(voucher.minOrderValue)}'
                                  '${voucher.endAt != null ? ' • HSD ${AppFormatters.formatDate(voucher.endAt!)}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(78, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: eligible
                                ? () => Navigator.of(context).pop(voucher)
                                : null,
                            child: Text(
                              isSelected
                                  ? 'Đã chọn'
                                  : (eligible ? 'Dùng ngay' : 'Chưa đủ'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ShippingOptionLabel extends StatelessWidget {
  const _ShippingOptionLabel({required this.option});

  final ShippingServiceOptionModel option;

  @override
  Widget build(BuildContext context) {
    final estimate = option.estimatedDeliveryTime
        ?.trim()
        .replaceFirst(RegExp(r'\s+days?$', caseSensitive: false), ' ngày')
        .replaceFirst(
          RegExp(r'\s+(?:gio|hours?)$', caseSensitive: false),
          ' giờ',
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${option.serviceName} (${AppFormatters.formatVnd(option.fee)})',
          style: const TextStyle(fontSize: 11.5),
        ),
        if (estimate != null && estimate.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            'Dự kiến giao: $estimate',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _CardSectionIcon extends StatelessWidget {
  const _CardSectionIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: AppColors.brandPrimarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 17, color: AppColors.brandPrimary),
    );
  }
}

class _SelectableOptionCard extends StatelessWidget {
  const _SelectableOptionCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badgeText,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color:
              selected ? AppColors.brandPrimaryTint : AppColors.surfaceCanvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.brandPrimary : AppColors.borderSubtle,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected ? AppColors.brandPrimary : AppColors.textMuted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (badgeText != null)
                        StatusPill(
                          label: badgeText!,
                          backgroundColor: AppColors.brandGoldSoft,
                          foregroundColor: AppColors.brandGoldDark,
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 15 : 13.5,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 18 : 14,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ??
                (isBold ? AppColors.brandPrimary : AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}
