import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/security/biometric_guard_service.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../chat/data/chat_api.dart';
import '../../notifications/data/notification_api.dart';
import '../../seller_onboarding/data/seller_onboarding_api.dart';

/// Account Hub screen with curved Forest Green profile header,
/// overlapping Order Status quick bar, and grouped menu card.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.user;
    final sellerStatus =
        user == null ? null : ref.watch(sellerApplicationStatusProvider);
    final canSell = sellerStatus?.isLoading == false &&
        sellerStatus?.valueOrNull?.canAccessSellerChannel == true;
    final unreadCount =
        ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0;
    final unreadChatCount =
        ref.watch(unreadChatCountProvider).valueOrNull ?? 0;
    final biometricEnabled =
        ref.watch(biometricGuardControllerProvider).valueOrNull ?? false;

    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.of(context).padding.top + 14,
              16,
              56,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.brandPrimaryDeep,
                  AppColors.brandPrimary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.eco_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'OCOP-Trust',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    if (user != null)
                      Material(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.push('/profile/edit'),
                          child: const SizedBox(
                            width: 38,
                            height: 38,
                            child: Icon(
                              Icons.edit_outlined,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                if (user == null)
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.white24,
                        child: Icon(
                          Icons.person_outline_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Chào mừng bạn!',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Đăng nhập để mua sắm & theo dõi đơn OCOP',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.brandPrimary,
                          minimumSize: const Size(98, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => context.push('/login'),
                        child: const Text(
                          'Đăng nhập',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: AppColors.brandPrimarySoft,
                          backgroundImage: user.avatarUrl != null &&
                                  user.avatarUrl!.isNotEmpty
                              ? CachedNetworkImageProvider(user.avatarUrl!)
                              : null,
                          child:
                              user.avatarUrl == null || user.avatarUrl!.isEmpty
                                  ? const Icon(
                                      Icons.person_rounded,
                                      color: AppColors.brandPrimary,
                                      size: 32,
                                    )
                                  : null,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.fullName.isNotEmpty
                                  ? user.fullName
                                  : user.email,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.25,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.email,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 7),
                            const StatusPill(
                              label: 'Thành viên OCOP',
                              backgroundColor: AppColors.brandGoldSoft,
                              foregroundColor: AppColors.brandGoldDark,
                              icon: Icons.workspace_premium_rounded,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  if (user != null) ...[
                    SurfaceCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          AppSectionHeader(
                            title: 'Đơn mua của tôi',
                            actionLabel: 'Xem tất cả',
                            onAction: () => context.push('/orders'),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _OrderQuickItem(
                                icon: Icons.receipt_long_rounded,
                                label: 'Chờ xác\nnhận',
                                bgColor: AppColors.brandGoldSoft,
                                iconColor: AppColors.brandGoldDark,
                                onTap: () => context.push('/orders'),
                              ),
                              _OrderQuickItem(
                                icon: Icons.inventory_2_outlined,
                                label: 'Đang chuẩn\nbị',
                                bgColor: AppColors.surfaceMuted,
                                iconColor: AppColors.textPrimary,
                                onTap: () => context.push('/orders'),
                              ),
                              _OrderQuickItem(
                                icon: Icons.local_shipping_outlined,
                                label: 'Đang giao',
                                bgColor: AppColors.brandPrimarySoft,
                                iconColor: AppColors.brandPrimary,
                                onTap: () => context.push('/orders'),
                              ),
                              _OrderQuickItem(
                                icon: Icons.star_outline_rounded,
                                label: 'Đánh giá',
                                bgColor: AppColors.statusInfoSoft,
                                iconColor: AppColors.statusInfo,
                                onTap: () => context.push('/reviews'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  SurfaceCard(
                    borderRadius: 20,
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        if (user != null) ...[
                          _AccountMenuRow(
                            icon: Icons.notifications_none_rounded,
                            iconBg: AppColors.statusDangerSoft,
                            iconColor: AppColors.statusDanger,
                            title: 'Thông báo',
                            trailingBadge: unreadCount > 0
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.statusDanger,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      unreadCount > 99 ? '99+' : '$unreadCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                : null,
                            onTap: () => context.push('/notifications'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.chat_bubble_outline_rounded,
                            iconBg: AppColors.brandPrimarySoft,
                            iconColor: AppColors.brandPrimary,
                            title: 'Tin nhắn',
                            trailingBadge: unreadChatCount > 0
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.statusDanger,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      unreadChatCount > 99
                                          ? '99+'
                                          : '$unreadChatCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                : null,
                            onTap: () => context.push('/chats'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.assignment_return_outlined,
                            iconBg: AppColors.brandGoldSoft,
                            iconColor: AppColors.brandGoldDark,
                            title: 'Trả hàng và hoàn tiền',
                            onTap: () => context.push('/return-requests'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.rate_review_outlined,
                            iconBg: AppColors.brandGoldSoft,
                            iconColor: AppColors.brandGoldDark,
                            title: 'Đánh giá của tôi',
                            onTap: () => context.push('/reviews'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.favorite_border_rounded,
                            iconBg: AppColors.statusDangerSoft,
                            iconColor: AppColors.statusDanger,
                            title: 'Sản phẩm yêu thích',
                            onTap: () => context.push('/favorites'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.storefront_outlined,
                            iconBg: AppColors.brandPrimarySoft,
                            iconColor: AppColors.brandPrimary,
                            title: 'Gian hàng OCOP theo dõi',
                            onTap: () => context.push('/favorites?tab=shops'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.location_on_outlined,
                            iconBg: AppColors.brandPrimarySoft,
                            iconColor: AppColors.brandPrimary,
                            title: 'Sổ địa chỉ giao hàng',
                            onTap: () => context.push('/addresses'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.account_balance_outlined,
                            iconBg: AppColors.surfaceMuted,
                            iconColor: AppColors.textPrimary,
                            title: 'Hồ sơ & Ngân hàng hoàn tiền',
                            onTap: () => context.push('/profile/edit'),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.lock_outline_rounded,
                            iconBg: AppColors.brandPrimarySoft,
                            iconColor: AppColors.brandPrimary,
                            title: 'Bảo mật & Đổi mật khẩu',
                            onTap: () {
                              ref
                                  .read(authControllerProvider.notifier)
                                  .clearError();
                              context.push('/security/password');
                            },
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountSwitchRow(
                            icon: Icons.fingerprint_rounded,
                            iconBg: AppColors.brandPrimarySoft,
                            iconColor: AppColors.brandPrimary,
                            title: 'Bảo vệ sinh trắc học',
                            subtitle: 'Vân tay / Face ID cho ngân hàng & mật khẩu',
                            value: biometricEnabled,
                            onChanged: (nextValue) async {
                              final result = await ref
                                  .read(
                                    biometricGuardControllerProvider.notifier,
                                  )
                                  .setGuardEnabled(nextValue);
                              if (context.mounted &&
                                  result.message != null &&
                                  result.message!.isNotEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(result.message!),
                                    backgroundColor: result.success
                                        ? null
                                        : AppColors.statusDanger,
                                  ),
                                );
                              }
                            },
                          ),
                          const Divider(height: 1, indent: 64),
                        ],
                        _AccountMenuRow(
                          icon: Icons.confirmation_number_outlined,
                          iconBg: AppColors.brandGoldSoft,
                          iconColor: AppColors.brandGoldDark,
                          title: 'Kho ưu đãi & Voucher OCOP',
                          onTap: () => context.push('/vouchers'),
                        ),
                        const Divider(height: 1, indent: 64),
                        _AccountMenuRow(
                          icon: Icons.auto_awesome_rounded,
                          iconBg: AppColors.brandGoldSoft,
                          iconColor: AppColors.brandGoldDark,
                          title: 'Trợ lý AI tư vấn OCOP',
                          trailingBadge: const StatusPill(
                            label: 'Mới',
                            backgroundColor: AppColors.brandGoldSoft,
                            foregroundColor: AppColors.brandGoldDark,
                          ),
                          onTap: () => context.push('/assistant'),
                        ),
                        if (user != null) ...[
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.store_mall_directory_outlined,
                            iconBg: AppColors.brandPrimarySoft,
                            iconColor: AppColors.brandPrimary,
                            title: canSell
                                ? 'Kênh Người bán'
                                : 'Đăng ký mở gian hàng OCOP',
                            onTap: () => context.push(
                              canSell ? '/seller' : '/seller/onboarding',
                            ),
                          ),
                          const Divider(height: 1, indent: 64),
                          _AccountMenuRow(
                            icon: Icons.verified_user_outlined,
                            iconBg: AppColors.brandPrimarySoft,
                            iconColor: AppColors.brandPrimary,
                            title: 'Khiếu nại & Bảo vệ người mua',
                            onTap: () => context.push('/orders'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (user != null) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.statusDanger,
                        backgroundColor: AppColors.surfaceCard,
                        side: BorderSide(
                          color: AppColors.statusDanger.withValues(alpha: 0.4),
                        ),
                      ),
                      onPressed: () =>
                          ref.read(authControllerProvider.notifier).logout(),
                      icon: const Icon(Icons.logout_rounded, size: 19),
                      label: const Text('Đăng xuất'),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderQuickItem extends StatelessWidget {
  const _OrderQuickItem({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountMenuRow extends StatelessWidget {
  const _AccountMenuRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.trailingBadge,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;
  final Widget? trailingBadge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (trailingBadge != null) ...[
              trailingBadge!,
              const SizedBox(width: 6),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountSwitchRow extends StatelessWidget {
  const _AccountSwitchRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: AppColors.brandPrimary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
