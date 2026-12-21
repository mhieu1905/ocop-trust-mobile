import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../features/cart/presentation/cart_controller.dart';

/// Persistent consumer navigation with a dedicated QR destination.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = navigationShell.currentIndex;
    final cartCount =
        ref.watch(cartControllerProvider).valueOrNull?.totalQuantity ?? 0;
    final textHeight = MediaQuery.textScalerOf(context).scale(22);

    final hasPreviousPage = ModalRoute.of(context)?.isFirst == false;
    final backReturnsHome = currentIndex != 0 && !hasPreviousPage;

    final scaffold = Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Container(
          height: 42 + textHeight,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowSoft,
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _NavTabItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Trang chủ',
                  isSelected: currentIndex == 0,
                  onTap: () => _onDestinationSelected(0),
                ),
                _NavTabItem(
                  icon: Icons.storefront_outlined,
                  activeIcon: Icons.storefront_rounded,
                  label: 'Nông sản',
                  isSelected: currentIndex == 1,
                  onTap: () => _onDestinationSelected(1),
                ),
                _NavTabItem(
                  icon: Icons.qr_code_scanner_rounded,
                  activeIcon: Icons.qr_code_scanner_rounded,
                  label: 'Quét QR',
                  isSelected: currentIndex == 2,
                  isScan: true,
                  onTap: () => _onDestinationSelected(2),
                ),
                _NavTabItem(
                  icon: Icons.shopping_bag_outlined,
                  activeIcon: Icons.shopping_bag_rounded,
                  label: 'Giỏ hàng',
                  badgeCount: cartCount,
                  isSelected: currentIndex == 3,
                  onTap: () => _onDestinationSelected(3),
                ),
                _NavTabItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Tài khoản',
                  isSelected: currentIndex == 4,
                  onTap: () => _onDestinationSelected(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return PopScope<Object?>(
      canPop: !backReturnsHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && backReturnsHome) _onDestinationSelected(0);
      },
      child: scaffold,
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.isScan = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isScan;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final foreground =
        isSelected || isScan ? AppColors.brandPrimary : AppColors.textSecondary;

    return Expanded(
      child: Semantics(
        label: label,
        selected: isSelected,
        button: true,
        value: badgeCount > 0 ? '$badgeCount sản phẩm' : null,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 40,
                        height: 29,
                        decoration: BoxDecoration(
                          color: isScan
                              ? AppColors.brandPrimary
                              : isSelected
                                  ? AppColors.brandPrimarySoft
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          isSelected ? activeIcon : icon,
                          color: isScan ? Colors.white : foreground,
                          size: 20,
                        ),
                      ),
                      if (badgeCount > 0)
                        Positioned(
                          right: -6,
                          top: -1,
                          child: Badge(
                            backgroundColor: AppColors.priceRed,
                            label:
                                Text(badgeCount > 99 ? '99+' : '$badgeCount'),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        height: 1.1,
                        fontSize: 10,
                        fontWeight: isSelected || isScan
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
