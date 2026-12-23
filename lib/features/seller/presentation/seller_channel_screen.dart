import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orders/data/order_models.dart';
import '../../seller_onboarding/data/seller_onboarding_api.dart';
import '../data/seller_channel_api.dart';
import 'seller_dashboard_cards.dart';
import 'seller_operations_screen.dart';

const sellerProductStatuses = {
  'DRAFT': 'Bản nháp',
  'PENDING_REVIEW': 'Chờ duyệt',
  'APPROVED': 'Đang bán',
  'REJECTED': 'Bị từ chối',
  'HIDDEN': 'Đã ẩn',
};

const sellerOrderStatuses = {
  'PENDING': 'Chờ xác nhận',
  'CONFIRMED': 'Đã xác nhận',
  'PROCESSING': 'Chờ lấy hàng',
  'SHIPPED': 'Đang giao',
  'DELIVERED': 'Đã giao',
  'COMPLETED': 'Hoàn thành',
  'CANCELLED': 'Đã hủy',
};

const double _floatingBarBottomSpace = 96;

class SellerAccess extends ConsumerWidget {
  const SellerAccess({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(authControllerProvider.select((value) => value.user)) ==
        null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kênh Người bán')),
        body: EmptyStateView(
          icon: Icons.person_outline,
          title: 'Vui lòng đăng nhập',
          subtitle: 'Đăng nhập để quản lý gian hàng của bạn.',
          actionLabel: 'Đăng nhập',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final status = ref.watch(sellerApplicationStatusProvider);
    if (status.valueOrNull?.canAccessSellerChannel == true &&
        !status.isLoading &&
        !status.hasError) {
      return child;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Kênh Người bán')),
      body: status.when(
        skipLoadingOnRefresh: false,
        loading: () => const LoadingStateView(),
        error: (_, __) => ErrorStateView(
          message: 'Không thể kiểm tra trạng thái gian hàng.',
          onRetry: () => ref.invalidate(sellerApplicationStatusProvider),
        ),
        data: (_) => EmptyStateView(
          icon: Icons.storefront_outlined,
          title: 'Gian hàng chưa đủ điều kiện hoạt động',
          subtitle: 'Bạn có thể kiểm tra trạng thái trong hồ sơ gian hàng.',
          actionLabel: 'Xem hồ sơ',
          onAction: () => context.push('/seller/onboarding'),
        ),
      ),
    );
  }
}

class SellerChannelScreen extends ConsumerStatefulWidget {
  const SellerChannelScreen({super.key});

  @override
  ConsumerState<SellerChannelScreen> createState() =>
      _SellerChannelScreenState();
}

class _SellerChannelScreenState extends ConsumerState<SellerChannelScreen> {
  int _section = 0;
  String? _orderStatus;
  int _orderFilterRevision = 0;

  void _showOrders(String? status) => setState(() {
        _orderStatus = status;
        _orderFilterRevision++;
        _section = 2;
      });

  void _selectSection(int index) {
    if (index == _section) return;
    HapticFeedback.selectionClick();
    if (index == 2) {
      _showOrders(null);
    } else {
      setState(() => _section = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      extendBody: true,
      body: switch (_section) {
        1 => _SellerProductListView(
            onBack: () => _selectSection(0),
          ),
        2 => _SellerOrderListView(
            key: ValueKey(_orderFilterRevision),
            initialStatus: _orderStatus,
            onBack: () => _selectSection(0),
          ),
        3 => const _ShopTools(),
        _ => _SellerOverview(
            onOrders: _showOrders,
            onProducts: () => _selectSection(1),
            onShop: () => _selectSection(3),
          ),
      },
      floatingActionButton: _section == 1
          ? Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: FloatingActionButton.extended(
                onPressed: () => context.push('/seller/products/new'),
                backgroundColor: AppColors.brandPrimaryDeep,
                foregroundColor: Colors.white,
                elevation: 3,
                shape: const StadiumBorder(),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text(
                  'Thêm sản phẩm',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
              ),
            )
          : null,
      bottomNavigationBar: _SellerFloatingBottomBar(
        selectedIndex: _section,
        onSelected: _selectSection,
        onAccountTap: () => context.go('/account'),
      ),
    );
  }
}

/// Floating elevated pill navigation bar paired with a circular account button.
class _SellerFloatingBottomBar extends StatelessWidget {
  const _SellerFloatingBottomBar({
    required this.selectedIndex,
    required this.onSelected,
    required this.onAccountTap,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onAccountTap;

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Tổng quan'),
      (Icons.inventory_2_outlined, Icons.inventory_2_rounded, 'Sản phẩm'),
      (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Đơn bán'),
      (Icons.storefront_outlined, Icons.storefront_rounded, 'Gian hàng'),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 62,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: AppColors.borderSubtle),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.shadowMedium,
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _NavPillItem(
                          icon: selectedIndex == i ? items[i].$2 : items[i].$1,
                          label: items[i].$3,
                          selected: selectedIndex == i,
                          onTap: () => onSelected(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Tooltip(
              message: 'Tài khoản mua hàng',
              child: Material(
                color: Colors.white.withValues(alpha: 0.96),
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.borderSubtle),
                ),
                elevation: 0,
                child: InkWell(
                  onTap: onAccountTap,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.shadowMedium,
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.brandPrimaryDark,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavPillItem extends StatelessWidget {
  const _NavPillItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(26),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: selected ? AppColors.brandPrimarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(26),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: selected
                      ? AppColors.brandPrimaryDark
                      : AppColors.textSecondary,
                ),
                const SizedBox(height: 1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? AppColors.brandPrimaryDark
                        : AppColors.textSecondary,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular elevated icon button used in top headers.
class _CircleHeaderButton extends StatelessWidget {
  const _CircleHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: Center(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.fromBorderSide(
                    BorderSide(color: AppColors.borderSubtle),
                  ),
                ),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    icon,
                    size: 20,
                    color: AppColors.brandPrimaryDark,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft mint-to-canvas header gradient shared across seller list tabs.
class _MintHeaderBackground extends StatelessWidget {
  const _MintHeaderBackground({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.headerMintTop,
            AppColors.surfaceCanvas,
          ],
        ),
      ),
      child: child,
    );
  }
}

// ============================================================================
// TAB 0 — OVERVIEW DASHBOARD
// ============================================================================

class _SellerOverview extends ConsumerWidget {
  const _SellerOverview({
    required this.onOrders,
    required this.onProducts,
    required this.onShop,
  });

  final ValueChanged<String?> onOrders;
  final VoidCallback onProducts;
  final VoidCallback onShop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopStatus =
        ref.watch(sellerApplicationStatusProvider).valueOrNull?.shop;
    final shopRecord = ref.watch(sellerShopProvider).valueOrNull;
    final shopName = sellerRecordText(
      shopRecord ?? const {},
      'name',
      shopStatus?.name ?? 'Kênh người bán',
    );
    final logoUrl = sellerRecordText(shopRecord ?? const {}, 'logoUrl');

    final recentProvider = sellerOrdersProvider((page: 1, status: null));
    final recent = ref.watch(recentProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(sellerOrdersProvider);
        ref.invalidate(sellerOverviewProvider);
        ref.invalidate(sellerInventoryProvider);
        ref.invalidate(sellerOperationsProvider);
        ref.invalidate(sellerShopProvider);
        await ref
            .read(recentProvider.future)
            .then<void>((_) {}, onError: (Object _) {});
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _MintHeaderBackground(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top identity bar
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: 'Mở hồ sơ gian hàng',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: onShop,
                                  borderRadius: BorderRadius.circular(14),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                      horizontal: 2,
                                    ),
                                    child: Row(
                                      children: [
                                        _ShopAvatar(url: logoUrl, radius: 22),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                shopName.isNotEmpty
                                                    ? shopName
                                                    : 'Kênh người bán',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              const Row(
                                                children: [
                                                  DecoratedBox(
                                                    decoration: BoxDecoration(
                                                      color: AppColors
                                                          .statusSuccess,
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: SizedBox(
                                                      width: 7,
                                                      height: 7,
                                                    ),
                                                  ),
                                                  SizedBox(width: 5),
                                                  Text(
                                                    'Đang hoạt động',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: AppColors
                                                          .brandPrimaryDark,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          _CircleHeaderButton(
                            icon: Icons.add_rounded,
                            tooltip: 'Thêm sản phẩm',
                            onPressed: () =>
                                context.push('/seller/products/new'),
                          ),
                          _CircleHeaderButton(
                            icon: Icons.notifications_none_rounded,
                            tooltip: 'Thông báo',
                            onPressed: () => context.push('/notifications'),
                          ),
                          const SizedBox(width: 8),
                          _CircleHeaderButton(
                            icon: Icons.chat_bubble_outline_rounded,
                            tooltip: 'Tin nhắn',
                            onPressed: () => context.push('/chats'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // 3-column soft mint KPI strip
                      const SellerKpiStrip(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              16,
              4,
              16,
              _floatingBarBottomSpace,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Order Queue Section
                const _SectionLabel(title: 'Cần xử lý'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (status, label, icon, color, bg) in const [
                      (
                        'PENDING',
                        'Chờ xác nhận',
                        Icons.schedule_rounded,
                        AppColors.statusWarning,
                        AppColors.statusWarningTint,
                      ),
                      (
                        'CONFIRMED',
                        'Chờ đóng gói',
                        Icons.inventory_2_outlined,
                        AppColors.brandPrimary,
                        AppColors.brandPrimarySoft,
                      ),
                      (
                        'PROCESSING',
                        'Chờ lấy hàng',
                        Icons.local_shipping_outlined,
                        AppColors.statusInfo,
                        AppColors.statusInfoSoft,
                      ),
                    ]) ...[
                      if (status != 'PENDING') const SizedBox(width: 10),
                      Expanded(
                        child: _OrderQueueCard(
                          status: status,
                          label: label,
                          icon: icon,
                          accentColor: color,
                          softColor: bg,
                          onTap: () => onOrders(status),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                // Secondary operations compact pair
                const Row(
                  children: [
                    Expanded(
                      child: _OperationCompactCard(
                        kind: SellerOperation.returns,
                        icon: Icons.assignment_return_outlined,
                        label: 'Trả hàng',
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: _OperationCompactCard(
                        kind: SellerOperation.reviews,
                        icon: Icons.star_outline_rounded,
                        label: 'Đánh giá',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const SellerAttentionBanner(),
                const SizedBox(height: 20),
                // Recent orders section
                Row(
                  children: [
                    const Expanded(child: _SectionLabel(title: 'Đơn gần đây')),
                    TextButton(
                      onPressed: () => onOrders(null),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.brandPrimaryDark,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Xem tất cả',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 18),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                recent.when(
                  loading: () => const SurfaceCard(
                    child: LoadingStateView(),
                  ),
                  error: (_, __) => SurfaceCard(
                    child: ErrorStateView(
                      message: 'Không thể tải đơn bán.',
                      onRetry: () => ref.invalidate(recentProvider),
                    ),
                  ),
                  data: (page) => page.items.isEmpty
                      ? const _SellerEmptyCard(
                          icon: Icons.receipt_long_outlined,
                          title: 'Chưa có đơn bán',
                          subtitle: 'Đơn mới của gian hàng sẽ hiện ở đây.',
                        )
                      : Column(
                          children: [
                            for (final order in page.items.take(3))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _SellerOrderCard(order: order),
                              ),
                          ],
                        ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
          letterSpacing: -0.2,
        ),
      );
}

class _OrderQueueCard extends ConsumerWidget {
  const _OrderQueueCard({
    required this.status,
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.softColor,
    required this.onTap,
  });

  final String status;
  final String label;
  final IconData icon;
  final Color accentColor;
  final Color softColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data =
        ref.watch(sellerOrdersProvider((page: 1, status: status))).valueOrNull;
    final count = data?.total ??
        (data == null || data.hasNext ? null : data.items.length);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: softColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              const SizedBox(height: 8),
              Text(
                count?.toString() ?? '—',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OperationCompactCard extends ConsumerWidget {
  const _OperationCompactCard({
    required this.kind,
    required this.icon,
    required this.label,
  });

  final SellerOperation kind;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isReview = kind == SellerOperation.reviews;
    final request = (
      kind: kind,
      page: 1,
      status: isReview ? null : 'PENDING',
      unreplied: isReview,
    );
    final result = ref.watch(sellerOperationsProvider(request)).valueOrNull;
    final count = result?.total ??
        (result?.hasNext == false ? result?.items.length : null);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => context.push(
          isReview
              ? '${kind.path}?unrepliedOnly=true'
              : '${kind.path}?status=PENDING',
        ),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.brandGoldSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: AppColors.brandGoldDark),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (count != null && count > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.brandGoldSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandGoldDark,
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 1 — PRODUCTS (INSPIRED BY REFERENCE SCREENSHOT 3)
// ============================================================================

class _SellerProductListView extends ConsumerStatefulWidget {
  const _SellerProductListView({required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<_SellerProductListView> createState() =>
      _SellerProductListViewState();
}

class _SellerProductListViewState
    extends ConsumerState<_SellerProductListView> {
  int _page = 1;
  String? _status;
  bool _isGrid = false;

  @override
  Widget build(BuildContext context) {
    final provider = sellerProductsProvider((page: _page, status: _status));
    final page = ref.watch(provider);
    final totalAll = ref
        .watch(sellerProductsProvider((page: 1, status: null)))
        .valueOrNull
        ?.total;
    final approvedCount = ref
        .watch(sellerProductsProvider((page: 1, status: 'APPROVED')))
        .valueOrNull
        ?.total;
    final pendingCount = ref
        .watch(sellerProductsProvider((page: 1, status: 'PENDING_REVIEW')))
        .valueOrNull
        ?.total;

    void refresh() {
      ref.invalidate(sellerProductsProvider);
      ref.invalidate(sellerInventoryProvider);
    }

    final summaryParts = <String>[
      if (approvedCount != null) '$approvedCount đang bán',
      if (pendingCount != null) '$pendingCount chờ duyệt',
    ];

    return Column(
      children: [
        _MintHeaderBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 10),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.chevron_left_rounded, size: 28),
                        color: AppColors.textPrimary,
                        tooltip: 'Tổng quan',
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Sản phẩm',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            if (summaryParts.isNotEmpty)
                              Text(
                                summaryParts.join(' · '),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ),
                      _CircleHeaderButton(
                        icon: Icons.refresh_rounded,
                        tooltip: 'Làm mới',
                        onPressed: refresh,
                      ),
                    ],
                  ),
                ),
                // Horizontal pill filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      for (final entry in {
                        '': 'Tất cả',
                        ...sellerProductStatuses,
                      }.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _FilterPillChip(
                            label: entry.value,
                            selected: (_status ?? '') == entry.key,
                            onSelected: (_) => setState(() {
                              _status = entry.key.isEmpty ? null : entry.key;
                              _page = 1;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // Utility row + alert banner + product list
        Expanded(
          child: page.when(
            loading: () => const LoadingStateView(),
            error: (error, _) => ErrorStateView(
              message: error is ApiException && error.statusCode == 403
                  ? 'Không thể truy cập Kênh Người bán. Hãy đăng nhập lại để cập nhật quyền.'
                  : 'Không thể tải sản phẩm của gian hàng.',
              onRetry: refresh,
            ),
            data: (result) {
              final countLabel = result.total ?? totalAll ?? result.items.length;
              return RefreshIndicator(
                onRefresh: () async {
                  refresh();
                  await ref
                      .read(provider.future)
                      .then<void>((_) {}, onError: (Object _) {});
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Text(
                                  '$countLabel sản phẩm',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const Spacer(),
                                _UtilityPillButton(
                                  icon: _isGrid
                                      ? Icons.view_agenda_outlined
                                      : Icons.grid_view_rounded,
                                  label: _isGrid ? 'Danh sách' : 'Lưới',
                                  onTap: () =>
                                      setState(() => _isGrid = !_isGrid),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const SellerAttentionBanner(),
                          ],
                        ),
                      ),
                    ),
                    if (result.items.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 90),
                          child: _SellerEmptyCard(
                            icon: Icons.inventory_2_outlined,
                            title: _status == null
                                ? 'Chưa có sản phẩm'
                                : 'Không có sản phẩm ${sellerProductStatuses[_status]?.toLowerCase()}',
                            subtitle:
                                'Thêm sản phẩm mới để bắt đầu bán trên OCOP-Trust.',
                            bare: true,
                          ),
                        ),
                      )
                    else if (_isGrid)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.72,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _SellerProductGridCard(
                              entry: result.items[index],
                            ),
                            childCount: result.items.length,
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
                        sliver: SliverList.separated(
                          itemCount: result.items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) =>
                              _SellerProductCard(entry: result.items[index]),
                        ),
                      ),
                    if (_page > 1 || result.hasNext)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 120),
                          child: _PaginationRow(
                            page: _page,
                            hasNext: result.hasNext,
                            onPrev: () => setState(() => _page--),
                            onNext: () => setState(() => _page++),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SellerProductCard extends StatelessWidget {
  const _SellerProductCard({required this.entry});
  final SellerProduct entry;

  @override
  Widget build(BuildContext context) {
    final product = entry.product;
    final stock = product.totalStock;
    final isLowStock = product.variants.isNotEmpty && stock <= 5;
    final isOutOfStock = product.variants.isNotEmpty && stock <= 0;
    final statusStyle = _productStatusColors(entry.status);
    final statusLabel = sellerProductStatuses[entry.status] ?? 'Chưa rõ';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => context.push('/seller/products/${product.id}'),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowSoft,
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Product thumbnail with corner badge
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 82,
                            height: 82,
                            color: AppColors.surfaceMuted,
                            child: product.mediaUrls.isEmpty
                                ? const Icon(
                                    Icons.inventory_2_outlined,
                                    color: AppColors.brandPrimary,
                                    size: 28,
                                  )
                                : CachedNetworkImage(
                                    imageUrl: product.mediaUrls.first,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => const Icon(
                                      Icons.image_outlined,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                          ),
                        ),
                        if (product.ocopStar > 0)
                          Positioned(
                            top: 5,
                            left: 5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandGoldSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${product.ocopStar}★',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brandGoldDark,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (product.variants.isNotEmpty) ...[
                            Text(
                              '${product.variants.length} phân loại',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${product.variants.length > 1 ? 'Từ ' : ''}${AppFormatters.formatVnd(product.minPrice)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.priceRed,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 13,
                                  color: isOutOfStock
                                      ? AppColors.priceRed
                                      : isLowStock
                                          ? AppColors.brandGoldDark
                                          : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isOutOfStock ? 'Hết hàng' : 'Kho $stock',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isLowStock
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isOutOfStock
                                        ? AppColors.priceRed
                                        : isLowStock
                                            ? AppColors.brandGoldDark
                                            : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ] else
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.statusWarningTint,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'Cần bổ sung giá & kho',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.brandGoldDark,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.borderLight),
              // Bottom action & status strip
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isLowStock
                            ? AppColors.statusWarningTint
                            : statusStyle.$2,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isLowStock) ...[
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 13,
                              color: isOutOfStock
                                  ? AppColors.priceRed
                                  : AppColors.brandGoldDark,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            isOutOfStock
                                ? 'Hết hàng'
                                : isLowStock
                                    ? 'Sắp hết hàng · còn $stock'
                                    : statusLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isOutOfStock
                                  ? AppColors.priceRed
                                  : isLowStock
                                      ? AppColors.brandGoldDark
                                      : statusStyle.$1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (entry.canEdit)
                      _SmallPillButton(
                        label: 'Sửa',
                        onTap: () =>
                            context.push('/seller/products/${product.id}/edit'),
                      )
                    else
                      _SmallPillButton(
                        label: 'Chi tiết',
                        onTap: () =>
                            context.push('/seller/products/${product.id}'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SellerProductGridCard extends StatelessWidget {
  const _SellerProductGridCard({required this.entry});
  final SellerProduct entry;

  @override
  Widget build(BuildContext context) {
    final product = entry.product;
    final statusStyle = _productStatusColors(entry.status);
    final statusLabel = sellerProductStatuses[entry.status] ?? 'Chưa rõ';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => context.push('/seller/products/${product.id}'),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: AppColors.surfaceMuted,
                      child: product.mediaUrls.isEmpty
                          ? const Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.brandPrimary,
                              size: 32,
                            )
                          : CachedNetworkImage(
                              imageUrl: product.mediaUrls.first,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) =>
                                  const Icon(Icons.image_outlined),
                            ),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusStyle.$2.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: statusStyle.$1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.variants.isNotEmpty
                          ? AppFormatters.formatVnd(product.minPrice)
                          : 'Chưa đặt giá',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.priceRed,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 2 — ORDERS (INSPIRED BY REFERENCE SCREENSHOT 2)
// ============================================================================

class _SellerOrderListView extends ConsumerStatefulWidget {
  const _SellerOrderListView({
    super.key,
    this.initialStatus,
    required this.onBack,
  });

  final String? initialStatus;
  final VoidCallback onBack;

  @override
  ConsumerState<_SellerOrderListView> createState() =>
      _SellerOrderListViewState();
}

class _SellerOrderListViewState extends ConsumerState<_SellerOrderListView> {
  int _page = 1;
  late String? _status = widget.initialStatus;

  @override
  Widget build(BuildContext context) {
    final provider = sellerOrdersProvider((page: _page, status: _status));
    final page = ref.watch(provider);
    void refresh() => ref.invalidate(sellerOrdersProvider);

    return Column(
      children: [
        _MintHeaderBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 10),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.chevron_left_rounded, size: 28),
                        color: AppColors.textPrimary,
                        tooltip: 'Tổng quan',
                      ),
                      const Expanded(
                        child: Text(
                          'Đơn hàng',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      _CircleHeaderButton(
                        icon: Icons.refresh_rounded,
                        tooltip: 'Làm mới',
                        onPressed: refresh,
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      for (final entry in {
                        '': 'Tất cả',
                        ...sellerOrderStatuses,
                      }.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _FilterPillChip(
                            label: entry.value,
                            selected: (_status ?? '') == entry.key,
                            onSelected: (_) => setState(() {
                              _status = entry.key.isEmpty ? null : entry.key;
                              _page = 1;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: page.when(
            loading: () => const LoadingStateView(),
            error: (error, _) => ErrorStateView(
              message: error is ApiException && error.statusCode == 403
                  ? 'Không thể truy cập Kênh Người bán. Hãy đăng nhập lại để cập nhật quyền.'
                  : 'Không thể tải đơn bán.',
              onRetry: refresh,
            ),
            data: (result) {
              if (result.items.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () async {
                    refresh();
                    await ref
                        .read(provider.future)
                        .then<void>((_) {}, onError: (Object _) {});
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.56,
                        child: _SellerEmptyCard(
                          icon: _status == 'PENDING'
                              ? Icons.schedule_rounded
                              : Icons.receipt_long_outlined,
                          title: _status == null
                              ? 'Chưa có đơn hàng'
                              : 'Không có đơn ${sellerOrderStatuses[_status]?.toLowerCase()}',
                          subtitle: 'Đơn mới sẽ hiện ở đây.',
                          bare: true,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async {
                  refresh();
                  await ref
                      .read(provider.future)
                      .then<void>((_) {}, onError: (Object _) {});
                },
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    _floatingBarBottomSpace + 12,
                  ),
                  itemCount: result.items.length +
                      ((_page > 1 || result.hasNext) ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index == result.items.length) {
                      return _PaginationRow(
                        page: _page,
                        hasNext: result.hasNext,
                        onPrev: () => setState(() => _page--),
                        onNext: () => setState(() => _page++),
                      );
                    }
                    return _SellerOrderCard(order: result.items[index]);
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SellerOrderCard extends StatelessWidget {
  const _SellerOrderCard({required this.order});
  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final item = order.items.firstOrNull;
    final colors = _orderStatusColors(order.orderStatus);
    final statusLabel =
        sellerOrderStatuses[order.orderStatus] ?? order.statusLabel;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => context.push('/seller/orders/${order.id}'),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowSoft,
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row: order no + status pill
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.receipt_outlined,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        order.orderNo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.$2,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.$1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (item != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Row(
                    children: [
                      SellerOrderThumbnail(productId: item.productId),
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
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${item.variantTitle} × ${item.quantity}${order.items.length > 1 ? ' · +${order.items.length - 1} món' : ''}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 1, color: AppColors.borderLight),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppFormatters.formatDateTime(order.createdAt),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      AppFormatters.formatVnd(order.totalAmount),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.priceRed,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 3 — SHOP PROFILE (INSPIRED BY REFERENCE SCREENSHOT 1)
// ============================================================================

class _ShopTools extends ConsumerWidget {
  const _ShopTools();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusShop =
        ref.watch(sellerApplicationStatusProvider).valueOrNull?.shop;
    final shopRecord = ref.watch(sellerShopProvider).valueOrNull;
    final overview = ref.watch(sellerOverviewProvider).valueOrNull;
    final inventory = ref.watch(sellerInventoryProvider).valueOrNull;

    final shopName = sellerRecordText(
      shopRecord ?? const {},
      'name',
      statusShop?.name ?? 'Gian hàng OCOP',
    );
    final coverUrl = sellerRecordText(shopRecord ?? const {}, 'coverUrl');
    final logoUrl = sellerRecordText(shopRecord ?? const {}, 'logoUrl');
    final province = sellerRecordText(shopRecord ?? const {}, 'province');
    final address = sellerRecordText(shopRecord ?? const {}, 'address');
    final locationText = [
      if (province.isNotEmpty) province,
      if (province.isEmpty && address.isNotEmpty) address,
    ].join(', ');

    final revenue = sellerRecordNumber(
      sellerRecordGroup(overview ?? const {}, 'revenue'),
      'grossRevenue',
    );
    final invSummary = sellerRecordGroup(inventory ?? const {}, 'summary');
    final alertCount = (sellerRecordNumber(invSummary, 'lowStockCount') +
            sellerRecordNumber(invSummary, 'outOfStockCount'))
        .toInt();

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(sellerShopProvider);
        ref.invalidate(sellerOverviewProvider);
        ref.invalidate(sellerInventoryProvider);
        await ref
            .read(sellerShopProvider.future)
            .then<void>((_) {}, onError: (Object _) {});
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Hero cover banner
                SizedBox(
                  height: 230,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (coverUrl.isNotEmpty)
                        CachedNetworkImage(
                          imageUrl: coverUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              const _DefaultCoverGradient(),
                        )
                      else
                        const _DefaultCoverGradient(),
                      // Bottom scrim for crisp white text readability
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x220E2419),
                              Color(0x440E2419),
                              Color(0xCC0E2419),
                            ],
                          ),
                        ),
                      ),
                      // Top-right floating edit pill
                      SafeArea(
                        bottom: false,
                        child: Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10, right: 16),
                            child: Material(
                              color: Colors.black.withValues(alpha: 0.48),
                              shape: const StadiumBorder(),
                              child: InkWell(
                                onTap: () => context.push('/seller/shop'),
                                customBorder: const StadiumBorder(),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Chỉnh sửa',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Avatar + shop name + status pill
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 34,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Semantics(
                              button: true,
                              label: 'Chỉnh sửa ảnh đại diện gian hàng',
                              child: Material(
                                color: Colors.transparent,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  onTap: () => context.push('/seller/shop'),
                                  customBorder: const CircleBorder(),
                                  child: Stack(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(2.5),
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: _ShopAvatar(
                                          url: logoUrl,
                                          radius: 30,
                                        ),
                                      ),
                                      Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            color: AppColors.brandPrimaryDark,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.camera_alt_rounded,
                                            size: 11,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    shopName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  if (locationText.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: Colors.white70,
                                        ),
                                        const SizedBox(width: 3),
                                        Expanded(
                                          child: Text(
                                            locationText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: Colors.white70,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 7),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.brandPrimarySoft,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'ĐANG HOẠT ĐỘNG',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandPrimaryDeep,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Rounded white top cap rising over cover bottom edge
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCanvas,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    child: SizedBox(height: 20),
                  ),
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              16,
              0,
              16,
              _floatingBarBottomSpace + 12,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SellerKpiStrip(showDeliveryRate: true),
                const SizedBox(height: 22),
                const _SectionLabel(title: 'Thông tin & quản lý'),
                const SizedBox(height: 10),
                // Grouped rounded white card with hairline dividers
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.borderSubtle),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadowSoft,
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _InfoMenuRow(
                        icon: Icons.payments_outlined,
                        iconBg: AppColors.brandPrimarySoft,
                        iconColor: AppColors.brandPrimaryDark,
                        label: 'DOANH THU 7 NGÀY',
                        value: AppFormatters.formatVnd(revenue),
                        onTap: () => context.push('/seller/payouts'),
                      ),
                      const Divider(
                        height: 1,
                        indent: 66,
                        color: AppColors.borderLight,
                      ),
                      _InfoMenuRow(
                        icon: Icons.storefront_outlined,
                        iconBg: AppColors.brandPrimarySoft,
                        iconColor: AppColors.brandPrimaryDark,
                        label: 'HỒ SƠ GIAN HÀNG',
                        value: shopName,
                        onTap: () => context.push('/seller/shop'),
                      ),
                      const Divider(
                        height: 1,
                        indent: 66,
                        color: AppColors.borderLight,
                      ),
                      _InfoMenuRow(
                        icon: Icons.warning_amber_rounded,
                        iconBg: alertCount > 0
                            ? AppColors.statusWarningTint
                            : AppColors.brandPrimarySoft,
                        iconColor: alertCount > 0
                            ? AppColors.brandGoldDark
                            : AppColors.brandPrimaryDark,
                        label: 'CẢNH BÁO KHO',
                        value: alertCount > 0
                            ? '$alertCount sản phẩm cần kiểm tra'
                            : 'Tồn kho ổn định',
                        onTap: () => context.push('/seller/inventory'),
                      ),
                      const Divider(
                        height: 1,
                        indent: 66,
                        color: AppColors.borderLight,
                      ),
                      _InfoMenuRow(
                        icon: Icons.account_balance_wallet_outlined,
                        iconBg: AppColors.statusInfoSoft,
                        iconColor: AppColors.statusInfo,
                        label: 'ĐỐI SOÁT GIAN HÀNG',
                        value: 'Lịch sử phí và thực nhận',
                        onTap: () => context.push('/seller/payouts'),
                      ),
                      const Divider(
                        height: 1,
                        indent: 66,
                        color: AppColors.borderLight,
                      ),
                      _InfoMenuRow(
                        icon: Icons.star_outline_rounded,
                        iconBg: AppColors.brandGoldSoft,
                        iconColor: AppColors.brandGoldDark,
                        label: 'ĐÁNH GIÁ KHÁCH HÀNG',
                        value: 'Xem và trả lời phản hồi',
                        onTap: () => context.push('/seller/reviews'),
                      ),
                      const Divider(
                        height: 1,
                        indent: 66,
                        color: AppColors.borderLight,
                      ),
                      _InfoMenuRow(
                        icon: Icons.assignment_return_outlined,
                        iconBg: AppColors.statusWarningTint,
                        iconColor: AppColors.brandGoldDark,
                        label: 'TRẢ HÀNG & HOÀN TIỀN',
                        value: 'Xử lý yêu cầu hậu mãi',
                        onTap: () => context.push('/seller/returns'),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _DefaultCoverGradient extends StatelessWidget {
  const _DefaultCoverGradient();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.brandPrimary,
            AppColors.brandPrimaryDeep,
          ],
        ),
      ),
    );
  }
}

class _InfoMenuRow extends StatelessWidget {
  const _InfoMenuRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// SHARED UI ATOMS
// ============================================================================

class _ShopAvatar extends StatelessWidget {
  const _ShopAvatar({required this.url, required this.radius});
  final String url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: AppColors.brandPrimarySoft,
        child: url.isEmpty
            ? Icon(
                Icons.storefront_rounded,
                size: radius,
                color: AppColors.brandPrimaryDark,
              )
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => Icon(
                  Icons.storefront_rounded,
                  size: radius,
                  color: AppColors.brandPrimaryDark,
                ),
              ),
      ),
    );
  }
}

class _FilterPillChip extends StatelessWidget {
  const _FilterPillChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.brandPrimaryDeep,
      backgroundColor: Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.brandPrimaryDeep : AppColors.borderSubtle,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? Colors.white : AppColors.textPrimary,
      ),
      onSelected: onSelected,
    );
  }
}

class _UtilityPillButton extends StatelessWidget {
  const _UtilityPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const StadiumBorder(
        side: BorderSide(color: AppColors.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: AppColors.brandPrimaryDark),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallPillButton extends StatelessWidget {
  const _SmallPillButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const StadiumBorder(
        side: BorderSide(color: AppColors.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Generous circular-icon empty state modeled on reference Screenshot 2.
class _SellerEmptyCard extends StatelessWidget {
  const _SellerEmptyCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.bare = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.brandGold.withValues(alpha: 0.45),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowSoft,
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: 40,
            color: AppColors.statusInfo,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.brandPrimaryDeep,
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );

    if (bare) {
      return Center(child: content);
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: content,
    );
  }
}

class _PaginationRow extends StatelessWidget {
  const _PaginationRow({
    required this.page,
    required this.hasNext,
    required this.onPrev,
    required this.onNext,
  });

  final int page;
  final bool hasNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Trang trước',
            onPressed: page > 1 ? onPrev : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text(
            'Trang $page',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          IconButton(
            tooltip: 'Trang sau',
            onPressed: hasNext ? onNext : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      );
}

(Color, Color) _orderStatusColors(String status) => switch (status) {
      'PENDING' => (AppColors.brandGoldDark, AppColors.statusWarningTint),
      'CONFIRMED' => (AppColors.brandPrimaryDark, AppColors.brandPrimarySoft),
      'PROCESSING' => (AppColors.statusInfo, AppColors.statusInfoSoft),
      'SHIPPED' => (AppColors.statusInfo, AppColors.statusInfoSoft),
      'DELIVERED' ||
      'COMPLETED' =>
        (AppColors.statusSuccess, AppColors.statusSuccessSoft),
      'CANCELLED' => (AppColors.priceRed, AppColors.statusDangerSoft),
      _ => (AppColors.textSecondary, AppColors.surfaceMuted),
    };

(Color, Color) _productStatusColors(String status) => switch (status) {
      'APPROVED' => (AppColors.statusSuccess, AppColors.statusSuccessSoft),
      'PENDING_REVIEW' => (
          AppColors.brandGoldDark,
          AppColors.statusWarningTint,
        ),
      'REJECTED' => (AppColors.priceRed, AppColors.statusDangerSoft),
      'HIDDEN' => (AppColors.textSecondary, AppColors.surfaceMuted),
      _ => (AppColors.textSecondary, AppColors.surfaceMuted),
    };

class SellerOrderThumbnail extends ConsumerWidget {
  const SellerOrderThumbnail({super.key, required this.productId});
  final String? productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = productId;
    final url = id == null || id.isEmpty
        ? null
        : ref
            .watch(sellerProductProvider(id))
            .valueOrNull
            ?.product
            .mediaUrls
            .firstOrNull;
    const fallback = Icon(
      Icons.inventory_2_outlined,
      color: AppColors.brandPrimary,
      size: 22,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 52,
        height: 52,
        color: AppColors.brandPrimarySoft,
        child: url == null || url.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}
