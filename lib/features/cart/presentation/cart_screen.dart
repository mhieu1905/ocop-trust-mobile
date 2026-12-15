import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/cart_models.dart';
import 'cart_controller.dart';

/// Multi-vendor shopping cart screen connected to `GET/PATCH/DELETE /cart/*`.
class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final Set<String> _busyItemIds = <String>{};
  bool _isClearing = false;

  Future<void> _updateQuantity(CartItemModel item, int nextQty) async {
    if (nextQty < 1 || nextQty > item.stock) {
      return;
    }
    await HapticFeedback.selectionClick();
    setState(() => _busyItemIds.add(item.id));
    try {
      await ref.read(cartControllerProvider.notifier).updateQuantity(
            itemId: item.id,
            quantity: nextQty,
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
    } finally {
      if (mounted) {
        setState(() => _busyItemIds.remove(item.id));
      }
    }
  }

  Future<void> _removeItem(CartItemModel item) async {
    setState(() => _busyItemIds.add(item.id));
    try {
      await ref.read(cartControllerProvider.notifier).removeItem(item.id);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyItemIds.remove(item.id));
      }
    }
  }

  Future<void> _confirmClearCart() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa toàn bộ giỏ hàng?'),
        content: const Text(
          'Tất cả nông sản hiện có trong giỏ hàng sẽ bị gỡ bỏ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusDanger,
              minimumSize: const Size(0, 42),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Xóa tất cả'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isClearing = true);
    try {
      await ref.read(cartControllerProvider.notifier).clearCart();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isClearing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    if (!authState.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Giỏ hàng')),
        body: EmptyStateView(
          icon: Icons.shopping_bag_outlined,
          title: 'Đăng nhập để xem giỏ hàng',
          subtitle:
              'Giỏ hàng đa gian hàng OCOP được đồng bộ an toàn theo tài khoản của bạn.',
          actionLabel: 'Đăng nhập ngay',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final cartAsync = ref.watch(cartControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Giỏ hàng'),
        actions: [
          cartAsync.maybeWhen(
            data: (cart) => cart.isEmpty
                ? const SizedBox.shrink()
                : TextButton(
                    onPressed: _isClearing ? null : _confirmClearCart,
                    child: const Text(
                      'Xóa hết',
                      style: TextStyle(color: AppColors.statusDanger),
                    ),
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: cartAsync.when(
        loading: () => const CardListSkeleton(itemCount: 3),
        error: (error, _) => ErrorStateView(
          message: error is ApiException
              ? error.message
              : 'Không thể tải giỏ hàng. Vui lòng thử lại.',
          onRetry: () => ref.read(cartControllerProvider.notifier).refresh(),
        ),
        data: (cart) {
          if (cart.isEmpty) {
            return EmptyStateView(
              icon: Icons.shopping_bag_outlined,
              title: 'Giỏ hàng của bạn đang trống',
              subtitle:
                  'Hãy chọn mua những đặc sản OCOP 3★–5★ chuẩn truy xuất nguồn gốc.',
              actionLabel: 'Khám phá nông sản',
              onAction: () => context.go('/catalog'),
            );
          }

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.brandPrimary,
                  onRefresh: () =>
                      ref.read(cartControllerProvider.notifier).refresh(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: cart.shopGroups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final group = cart.shopGroups[index];
                      return _ShopCartGroupCard(
                        group: group,
                        busyItemIds: _busyItemIds,
                        onUpdateQuantity: _updateQuantity,
                        onRemoveItem: _removeItem,
                      );
                    },
                  ),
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
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tổng cộng (${cart.totalQuantity} sản phẩm)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppFormatters.formatVnd(cart.totalAmount),
                                style: const TextStyle(
                                  fontSize: 18.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: AppColors.priceRed,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.brandGoldCta,
                              foregroundColor: AppColors.brandGoldCtaText,
                            ),
                            onPressed: () => context.push('/checkout'),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Thanh toán',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ShopCartGroupCard extends StatelessWidget {
  const _ShopCartGroupCard({
    required this.group,
    required this.busyItemIds,
    required this.onUpdateQuantity,
    required this.onRemoveItem,
  });

  final ShopCartGroupModel group;
  final Set<String> busyItemIds;
  final Future<void> Function(CartItemModel item, int nextQty) onUpdateQuantity;
  final Future<void> Function(CartItemModel item) onRemoveItem;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.brandPrimarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  size: 16,
                  color: AppColors.brandPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  group.shopName,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                AppFormatters.formatVnd(group.shopTotal),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandPrimary,
                ),
              ),
            ],
          ),
          const Divider(height: 22),
          for (var i = 0; i < group.items.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: AppColors.borderLight),
              ),
            _CartItemRow(
              item: group.items[i],
              isBusy: busyItemIds.contains(group.items[i].id),
              onUpdateQuantity: onUpdateQuantity,
              onRemoveItem: onRemoveItem,
            ),
          ],
        ],
      ),
    );
  }
}

class _CartItemRow extends StatelessWidget {
  const _CartItemRow({
    required this.item,
    required this.isBusy,
    required this.onUpdateQuantity,
    required this.onRemoveItem,
  });

  final CartItemModel item;
  final bool isBusy;
  final Future<void> Function(CartItemModel item, int nextQty) onUpdateQuantity;
  final Future<void> Function(CartItemModel item) onRemoveItem;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: item.imageUrl != null && item.imageUrl!.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: item.imageUrl!,
                  width: 76,
                  height: 76,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => const ShimmerBox(
                    width: 76,
                    height: 76,
                    borderRadius: 12,
                  ),
                )
              : Container(
                  width: 76,
                  height: 76,
                  color: AppColors.brandPrimaryTint,
                  child: const Icon(
                    Icons.eco_rounded,
                    color: AppColors.brandPrimary,
                  ),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.productName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCanvas,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.variantTitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppFormatters.formatVnd(item.price),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCanvas,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniQtyButton(
                          icon: Icons.remove_rounded,
                          onPressed: isBusy || item.quantity <= 1
                              ? null
                              : () => onUpdateQuantity(item, item.quantity - 1),
                        ),
                        SizedBox(
                          width: 32,
                          child: Center(
                            child: isBusy
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.brandPrimary,
                                    ),
                                  )
                                : Text(
                                    '${item.quantity}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        _MiniQtyButton(
                          icon: Icons.add_rounded,
                          onPressed: isBusy || item.quantity >= item.stock
                              ? null
                              : () => onUpdateQuantity(item, item.quantity + 1),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Xóa sản phẩm',
                    visualDensity: VisualDensity.compact,
                    onPressed: isBusy ? null : () => onRemoveItem(item),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.statusDanger,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniQtyButton extends StatelessWidget {
  const _MiniQtyButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onPressed,
      child: SizedBox(
        width: 30,
        height: 30,
        child: Icon(
          icon,
          size: 16,
          color: onPressed == null
              ? AppColors.textMuted
              : AppColors.textPrimary,
        ),
      ),
    );
  }
}
