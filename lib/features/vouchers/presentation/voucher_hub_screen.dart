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
import '../../checkout/data/voucher_api.dart';
import '../../checkout/data/voucher_models.dart';

/// Filter modes for the standalone OCOP Voucher Hub screen.
enum VoucherFilterMode {
  all('Tất cả'),
  shipping('Freeship'),
  platform('Voucher Sàn'),
  shop('Voucher Shop');

  const VoucherFilterMode(this.labelVi);
  final String labelVi;
}

/// Fetches all publicly available active vouchers from `GET /vouchers/available`.
final availableVouchersHubProvider =
    FutureProvider.autoDispose<List<VoucherModel>>((ref) async {
  return ref.watch(voucherApiProvider).getAvailableVouchers();
});

/// Standalone OCOP Voucher Hub screen allowing consumers to browse,
/// filter, copy codes, and jump straight to shopping or cart checkout.
class VoucherHubScreen extends ConsumerStatefulWidget {
  const VoucherHubScreen({super.key});

  @override
  ConsumerState<VoucherHubScreen> createState() => _VoucherHubScreenState();
}

class _VoucherHubScreenState extends ConsumerState<VoucherHubScreen> {
  VoucherFilterMode _filter = VoucherFilterMode.all;

  List<VoucherModel> _applyFilter(List<VoucherModel> vouchers) {
    switch (_filter) {
      case VoucherFilterMode.all:
        return vouchers;
      case VoucherFilterMode.shipping:
        return vouchers.where((v) => v.isShippingVoucher).toList();
      case VoucherFilterMode.platform:
        return vouchers
            .where((v) => v.isPlatformVoucher && !v.isShippingVoucher)
            .toList();
      case VoucherFilterMode.shop:
        return vouchers.where((v) => !v.isPlatformVoucher).toList();
    }
  }

  Future<void> _copyVoucherCode(VoucherModel voucher) async {
    await HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: voucher.code));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép mã ${voucher.code}. Áp dụng tại bước Thanh toán.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vouchersAsync = ref.watch(availableVouchersHubProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      appBar: AppBar(
        title: const Text('Kho ưu đãi & Voucher OCOP'),
        actions: [
          IconButton(
            tooltip: 'Tải lại danh sách ưu đãi',
            onPressed: () => ref.invalidate(availableVouchersHubProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.surfaceCard,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: VoucherFilterMode.values.map((mode) {
                  final isSelected = _filter == mode;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(mode.labelVi),
                      selected: isSelected,
                      onSelected: (_) => setState(() => _filter = mode),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: vouchersAsync.when(
              loading: () => const CardListSkeleton(itemCount: 4),
              error: (error, _) => ErrorStateView(
                message: error is ApiException
                    ? error.message
                    : 'Không thể tải danh sách voucher ưu đãi.',
                onRetry: () => ref.invalidate(availableVouchersHubProvider),
              ),
              data: (vouchers) {
                final filtered = _applyFilter(vouchers);
                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.confirmation_number_outlined,
                    title: 'Chưa có ưu đãi phù hợp',
                    subtitle: _filter == VoucherFilterMode.all
                        ? 'Hiện tại chưa có mã giảm giá nào đang mở. Quay lại sau nhé!'
                        : 'Không có voucher thuộc nhóm "${_filter.labelVi}".',
                    actionLabel: _filter == VoucherFilterMode.all
                        ? 'Khám phá nông sản'
                        : 'Xem tất cả ưu đãi',
                    onAction: () {
                      if (_filter == VoucherFilterMode.all) {
                        context.go('/catalog');
                      } else {
                        setState(() => _filter = VoucherFilterMode.all);
                      }
                    },
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(availableVouchersHubProvider);
                    await ref.read(availableVouchersHubProvider.future);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final voucher = filtered[index];
                      return _VoucherTicketCard(
                        voucher: voucher,
                        onCopy: () => _copyVoucherCode(voucher),
                        onUseNow: () async {
                          await _copyVoucherCode(voucher);
                          if (context.mounted) {
                            context.go('/cart');
                          }
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VoucherTicketCard extends StatelessWidget {
  const _VoucherTicketCard({
    required this.voucher,
    required this.onCopy,
    required this.onUseNow,
  });

  final VoucherModel voucher;
  final VoidCallback onCopy;
  final VoidCallback onUseNow;

  @override
  Widget build(BuildContext context) {
    final isShipping = voucher.isShippingVoucher;
    final accentBg = isShipping
        ? AppColors.brandPrimarySoft
        : (voucher.isPlatformVoucher
            ? AppColors.brandGoldSoft
            : AppColors.surfaceMuted);
    final accentFg = isShipping
        ? AppColors.brandPrimary
        : (voucher.isPlatformVoucher
            ? AppColors.brandGoldDark
            : AppColors.textPrimary);

    final remainingCount = voucher.usageLimit != null
        ? (voucher.usageLimit! - voucher.usedCount).clamp(0, voucher.usageLimit!)
        : null;

    return SurfaceCard(
      padding: EdgeInsets.zero,
      borderRadius: 18,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 96,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              decoration: BoxDecoration(
                color: accentBg,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(17),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isShipping
                        ? Icons.local_shipping_rounded
                        : Icons.confirmation_number_rounded,
                    color: accentFg,
                    size: 26,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    voucher.badgeLabel,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: accentFg,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Text(
                            voucher.code,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: AppColors.brandPrimaryDeep,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (remainingCount != null)
                          Text(
                            'Còn $remainingCount lượt',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      voucher.discountSummary,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (voucher.name.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        voucher.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        if (voucher.minOrderValue > 0)
                          Text(
                            'Đơn tối thiểu ${AppFormatters.formatVnd(voucher.minOrderValue)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (voucher.endAt != null)
                          Text(
                            'HSD: ${AppFormatters.formatDate(voucher.endAt!)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: onCopy,
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            label: const Text('Sao chép'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: onUseNow,
                            child: const Text('Dùng ngay'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
