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
import '../../checkout/data/checkout_models.dart';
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
  final Set<String> _deselectedItemIds = <String>{};
  bool _isClearing = false;

  void _toggleItemSelection(String itemId, bool selected) {
    HapticFeedback.selectionClick();
    setState(() {
      if (selected) {
        _deselectedItemIds.remove(itemId);
      } else {
        _deselectedItemIds.add(itemId);
      }
    });
  }

  void _toggleShopSelection(ShopCartGroupModel group, bool selected) {
    HapticFeedback.selectionClick();
    setState(() {
      for (final item in group.items) {
        if (selected) {
          _deselectedItemIds.remove(item.id);
        } else {
          _deselectedItemIds.add(item.id);
        }
      }
    });
  }

  void _toggleAllSelection(CartModel cart, bool selected) {
    HapticFeedback.selectionClick();
    setState(() {
      if (selected) {
        _deselectedItemIds.clear();
      } else {
        _deselectedItemIds
          ..clear()
          ..addAll(cart.allItemIds);
      }
    });
  }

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

          final allIds = cart.allItemIds;
          final selectedIds = allIds.difference(_deselectedItemIds);
          final selectedCart = cart.subsetByItemIds(selectedIds);
          final isAllSelected =
              allIds.isNotEmpty && selectedIds.length == allIds.length;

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
                        selectedItemIds: selectedIds,
                        onToggleShop: (selected) =>
                            _toggleShopSelection(group, selected),
                        onToggleItem: _toggleItemSelection,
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
                    padding: const EdgeInsets.fromLTRB(10, 10, 16, 12),
                    child: Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () =>
                              _toggleAllSelection(cart, !isAllSelected),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: isAllSelected,
                                activeColor: AppColors.brandPrimary,
                                onChanged: (checked) => _toggleAllSelection(
                                  cart,
                                  checked ?? false,
                                ),
                              ),
                              const Text(
                                'Tất cả',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Đã chọn ${selectedCart.totalQuantity} SP',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                AppFormatters.formatVnd(
                                  selectedCart.totalAmount,
                                ),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: AppColors.priceRed,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.brandGoldCta,
                            foregroundColor: AppColors.brandGoldCtaText,
                            disabledBackgroundColor: AppColors.borderSubtle,
                            disabledForegroundColor: AppColors.textSecondary,
                            minimumSize: const Size(124, 46),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: selectedIds.isEmpty
                              ? null
                              : () => context.push(
                                    '/checkout',
                                    extra: CheckoutRouteArgs(
                                      cartItemIds: selectedIds.toList(),
                                    ),
                                  ),
                          child: Text(
                            'Mua (${selectedCart.totalQuantity})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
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
    required this.selectedItemIds,
    required this.onToggleShop,
    required this.onToggleItem,
    required this.onUpdateQuantity,
    required this.onRemoveItem,
  });

  final ShopCartGroupModel group;
  final Set<String> busyItemIds;
  final Set<String> selectedItemIds;
  final ValueChanged<bool> onToggleShop;
  final void Function(String itemId, bool selected) onToggleItem;
  final Future<void> Function(CartItemModel item, int nextQty) onUpdateQuantity;
  final Future<void> Function(CartItemModel item) onRemoveItem;

  @override
  Widget build(BuildContext context) {
    final selectedCount =
        group.items.where((item) => selectedItemIds.contains(item.id)).length;
    final allInShopSelected =
        group.items.isNotEmpty && selectedCount == group.items.length;
    final selectedShopTotal = group.items
        .where((item) => selectedItemIds.contains(item.id))
        .fold<num>(0, (sum, item) => sum + item.totalPrice);

    return SurfaceCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: kMinInteractiveDimension,
                height: kMinInteractiveDimension,
                child: Checkbox(
                  value: allInShopSelected,
                  activeColor: AppColors.brandPrimary,
                  onChanged: (checked) => onToggleShop(checked ?? false),
                ),
              ),
              const SizedBox(width: 6),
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
                AppFormatters.formatVnd(selectedShopTotal),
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
              isSelected: selectedItemIds.contains(group.items[i].id),
              isBusy: busyItemIds.contains(group.items[i].id),
              onToggleSelected: (checked) =>
                  onToggleItem(group.items[i].id, checked),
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
    required this.isSelected,
    required this.isBusy,
    required this.onToggleSelected,
    required this.onUpdateQuantity,
    required this.onRemoveItem,
  });

  final CartItemModel item;
  final bool isSelected;
  final bool isBusy;
  final ValueChanged<bool> onToggleSelected;
  final Future<void> Function(CartItemModel item, int nextQty) onUpdateQuantity;
  final Future<void> Function(CartItemModel item) onRemoveItem;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20, right: 4),
          child: SizedBox(
            width: kMinInteractiveDimension,
            height: kMinInteractiveDimension,
            child: Checkbox(
              value: isSelected,
              activeColor: AppColors.brandPrimary,
              onChanged: (checked) => onToggleSelected(checked ?? false),
            ),
          ),
        ),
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
              if (item.isPreOrder) ...[
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.brandGoldSoft,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.brandGold),
                  ),
                  child: Text(
                    'Đặt trước • chuẩn bị ${item.preOrderLeadDays ?? 2} ngày',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandGoldDark,
                    ),
                  ),
                ),
              ],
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
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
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
                        Flexible(
                          child: SizedBox(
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
                  IconButton(
                    tooltip: 'Xóa sản phẩm',
                    constraints: const BoxConstraints(
                      minWidth: kMinInteractiveDimension,
                      minHeight: kMinInteractiveDimension,
                    ),
                    padding: EdgeInsets.zero,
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
        width: kMinInteractiveDimension,
        height: kMinInteractiveDimension,
        child: Icon(
          icon,
          size: 16,
          color:
              onPressed == null ? AppColors.textMuted : AppColors.textPrimary,
        ),
      ),
    );
  }
}
