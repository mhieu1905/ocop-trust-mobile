import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/media/media_upload_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/order_models.dart';
import '../data/orders_api.dart';

/// Orders management screen wired to `GET /orders`, `PATCH /orders/:id/cancel`,
/// `POST /reviews`, and `POST /orders/:id/return-requests` with Media upload.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  static const List<(String?, String)> _statusTabs = <(String?, String)>[
    (null, 'Tất cả'),
    ('PENDING', 'Chờ xác nhận'),
    ('PROCESSING', 'Chờ lấy hàng'),
    ('SHIPPED', 'Đang giao'),
    ('DELIVERED', 'Đã giao'),
    ('COMPLETED', 'Hoàn thành'),
    ('CANCELLED', 'Đã hủy'),
  ];

  String? _selectedStatus;

  void _refreshOrders() {
    ref.invalidate(myOrdersProvider(_selectedStatus));
  }

  Future<void> _openCancelDialog(OrderModel order) async {
    final reasonCtrl = TextEditingController();
    final bankNameCtrl = TextEditingController();
    final bankAccCtrl = TextEditingController();
    final bankHolderCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        bool submitting = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Hủy đơn ${order.orderNo}'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: reasonCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Lý do hủy đơn',
                          hintText: 'VD: Đổi địa chỉ giao hàng...',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Vui lòng nhập lý do hủy'
                            : null,
                      ),
                      if (order.isPaid) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Đơn đã thanh toán: nhập tài khoản ngân hàng nhận hoàn tiền (nếu hồ sơ chưa lưu):',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: bankNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tên ngân hàng',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: bankAccCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Số tài khoản',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: bankHolderCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tên chủ tài khoản',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      submitting ? null : () => Navigator.of(context).pop(false),
                  child: const Text('Đóng'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.statusDanger,
                    minimumSize: const Size(0, 42),
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }
                          setDialogState(() => submitting = true);
                          try {
                            await ref.read(ordersApiProvider).cancelOrder(
                                  order.id,
                                  reason: reasonCtrl.text,
                                  bankName: bankNameCtrl.text,
                                  bankAccountNumber: bankAccCtrl.text,
                                  bankAccountName: bankHolderCtrl.text,
                                );
                            if (context.mounted) {
                              Navigator.of(context).pop(true);
                            }
                          } on ApiException catch (error) {
                            setDialogState(() => submitting = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(error.message),
                                  backgroundColor: AppColors.statusDanger,
                                ),
                              );
                            }
                          }
                        },
                  child: Text(submitting ? 'Đang hủy...' : 'Xác nhận hủy'),
                ),
              ],
            );
          },
        );
      },
    );

    reasonCtrl.dispose();
    bankNameCtrl.dispose();
    bankAccCtrl.dispose();
    bankHolderCtrl.dispose();

    if (confirmed == true && mounted) {
      _refreshOrders();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã hủy đơn hàng thành công.')),
      );
    }
  }

  Future<void> _openReviewSheet(OrderItemModel item) async {
    final contentCtrl = TextEditingController();
    final picker = ImagePicker();
    int rating = 5;
    final uploadedMedia = <UploadedMediaResult>[];
    bool isUploading = false;
    bool isSubmitting = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Đánh giá: ${item.productName}',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final star = index + 1;
                        return IconButton(
                          onPressed: () => setSheetState(() => rating = star),
                          icon: Icon(
                            star <= rating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: AppColors.brandGold,
                            size: 36,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: contentCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Cảm nhận của bạn về nông sản OCOP',
                        hintText: 'Chất lượng tươi ngon, đóng gói cẩn thận...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                          ),
                          onPressed: (isUploading || uploadedMedia.length >= 5)
                              ? null
                              : () async {
                                  final picked = await picker.pickImage(
                                    source: ImageSource.gallery,
                                    imageQuality: 85,
                                  );
                                  if (picked == null) {
                                    return;
                                  }
                                  setSheetState(() => isUploading = true);
                                  try {
                                    final media = await ref
                                        .read(mediaUploadServiceProvider)
                                        .uploadPickedImage(
                                          file: picked,
                                          purpose: MediaPurpose.review,
                                        );
                                    setSheetState(() {
                                      uploadedMedia.add(media);
                                      isUploading = false;
                                    });
                                  } on ApiException catch (error) {
                                    setSheetState(() => isUploading = false);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(error.message),
                                          backgroundColor:
                                              AppColors.statusDanger,
                                        ),
                                      );
                                    }
                                  }
                                },
                          icon: isUploading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add_a_photo_outlined, size: 18),
                          label: Text(
                            'Thêm ảnh (${uploadedMedia.length}/5)',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: (isSubmitting || isUploading)
                          ? null
                          : () async {
                              setSheetState(() => isSubmitting = true);
                              try {
                                await ref.read(ordersApiProvider).createReview(
                                      productId: item.productId,
                                      orderItemId: item.id,
                                      rating: rating,
                                      content: contentCtrl.text,
                                      mediaIds: uploadedMedia
                                          .map((m) => m.id)
                                          .toList(),
                                    );
                                if (context.mounted) {
                                  Navigator.of(context).pop(true);
                                }
                              } on ApiException catch (error) {
                                setSheetState(() => isSubmitting = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(error.message),
                                      backgroundColor: AppColors.statusDanger,
                                    ),
                                  );
                                }
                              }
                            },
                      child: Text(
                        isSubmitting ? 'Đang gửi...' : 'Gửi đánh giá',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    contentCtrl.dispose();
    if (submitted == true && mounted) {
      _refreshOrders();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cảm ơn bạn đã gửi đánh giá!')),
      );
    }
  }

  Future<void> _openReturnRequestSheet(OrderModel order) async {
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController(
      text: order.totalAmount.toInt().toString(),
    );
    final picker = ImagePicker();
    String requestType = 'REFUND_ONLY';
    String reason = 'DAMAGED_PRODUCT';
    final uploadedMedia = <UploadedMediaResult>[];
    bool isUploading = false;
    bool isSubmitting = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Khiếu nại / Trả hàng (${order.orderNo})',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: requestType,
                      decoration: const InputDecoration(
                        labelText: 'Hình thức yêu cầu',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'REFUND_ONLY',
                          child: Text(
                            'Hoàn tiền không cần trả hàng (nông sản tươi)',
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'RETURN_AND_REFUND',
                          child: Text('Trả hàng & Hoàn tiền'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setSheetState(() => requestType = v);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: reason,
                      decoration: const InputDecoration(labelText: 'Lý do'),
                      items: const [
                        DropdownMenuItem(
                          value: 'DAMAGED_PRODUCT',
                          child: Text('Sản phẩm hư hỏng / dập nát'),
                        ),
                        DropdownMenuItem(
                          value: 'EXPIRED_OR_POOR_QUALITY',
                          child: Text('Hết hạn / chất lượng kém'),
                        ),
                        DropdownMenuItem(
                          value: 'WRONG_PRODUCT',
                          child: Text('Giao sai sản phẩm'),
                        ),
                        DropdownMenuItem(
                          value: 'MISSING_ITEMS',
                          child: Text('Thiếu số lượng hàng'),
                        ),
                        DropdownMenuItem(
                          value: 'COUNTERFEIT_OCOP',
                          child: Text('Nghi ngờ hàng giả / sai nguồn gốc OCOP'),
                        ),
                        DropdownMenuItem(
                          value: 'OTHER',
                          child: Text('Lý do khác'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setSheetState(() => reason = v);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Số tiền yêu cầu hoàn (VND) *',
                        hintText: 'Tối thiểu 1000',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Mô tả chi tiết tình trạng hàng *',
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: (isUploading || uploadedMedia.length >= 5)
                          ? null
                          : () async {
                              final picked = await picker.pickImage(
                                source: ImageSource.gallery,
                                imageQuality: 85,
                              );
                              if (picked == null) {
                                return;
                              }
                              setSheetState(() => isUploading = true);
                              try {
                                final media = await ref
                                    .read(mediaUploadServiceProvider)
                                    .uploadPickedImage(
                                      file: picked,
                                      purpose: MediaPurpose.returnEvidence,
                                    );
                                setSheetState(() {
                                  uploadedMedia.add(media);
                                  isUploading = false;
                                });
                              } on ApiException catch (error) {
                                setSheetState(() => isUploading = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(error.message),
                                      backgroundColor: AppColors.statusDanger,
                                    ),
                                  );
                                }
                              }
                            },
                      icon: isUploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(
                        'Đính kèm ảnh bằng chứng (${uploadedMedia.length}/5)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: (isSubmitting || isUploading)
                          ? null
                          : () async {
                              final description = descCtrl.text.trim();
                              final parsedAmount = num.tryParse(
                                amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                              );
                              if (description.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Vui lòng nhập mô tả chi tiết tình trạng hàng.',
                                    ),
                                    backgroundColor: AppColors.statusDanger,
                                  ),
                                );
                                return;
                              }
                              if (parsedAmount == null || parsedAmount < 1000) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Số tiền yêu cầu hoàn tối thiểu 1.000đ.',
                                    ),
                                    backgroundColor: AppColors.statusDanger,
                                  ),
                                );
                                return;
                              }
                              setSheetState(() => isSubmitting = true);
                              try {
                                await ref
                                    .read(ordersApiProvider)
                                    .createReturnRequest(
                                      order.id,
                                      requestType: requestType,
                                      reason: reason,
                                      description: description,
                                      requestedAmount: parsedAmount,
                                      evidenceMediaIds: uploadedMedia
                                          .map((m) => m.id)
                                          .toList(),
                                    );
                                if (context.mounted) {
                                  Navigator.of(context).pop(true);
                                }
                              } on ApiException catch (error) {
                                setSheetState(() => isSubmitting = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(error.message),
                                      backgroundColor: AppColors.statusDanger,
                                    ),
                                  );
                                }
                              }
                            },
                      child: Text(
                        isSubmitting ? 'Đang gửi...' : 'Gửi yêu cầu khiếu nại',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    descCtrl.dispose();
    if (submitted == true && mounted) {
      _refreshOrders();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi yêu cầu khiếu nại / trả hàng.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    if (!authState.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đơn mua của tôi')),
        body: EmptyStateView(
          icon: Icons.receipt_long_outlined,
          title: 'Đăng nhập để xem đơn hàng',
          subtitle:
              'Theo dõi trạng thái giao hàng, đánh giá và bảo vệ người mua.',
          actionLabel: 'Đăng nhập',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final ordersAsync = ref.watch(myOrdersProvider(_selectedStatus));

    return Scaffold(
      appBar: AppBar(title: const Text('Đơn mua của tôi')),
      body: Column(
        children: [
          Container(
            color: AppColors.surfaceCard,
            height: 52,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: _statusTabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final (statusValue, label) = _statusTabs[index];
                final selected = _selectedStatus == statusValue;
                return GestureDetector(
                  onTap: () => setState(() => _selectedStatus = statusValue),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 170),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.brandPrimary
                          : AppColors.surfaceCanvas,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected
                            ? AppColors.brandPrimary
                            : AppColors.borderSubtle,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color:
                            selected ? Colors.white : AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ordersAsync.when(
              loading: () => const CardListSkeleton(itemCount: 4),
              error: (error, _) => ErrorStateView(
                message: error is ApiException
                    ? error.message
                    : 'Không thể tải danh sách đơn hàng.',
                onRetry: _refreshOrders,
              ),
              data: (orders) {
                if (orders.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'Chưa có đơn hàng nào',
                    subtitle:
                        'Hãy khám phá các sản phẩm nông sản OCOP chuẩn truy xuất nguồn gốc.',
                    actionLabel: 'Mua sắm ngay',
                    onAction: () => context.go('/catalog'),
                  );
                }

                return RefreshIndicator(
                  color: AppColors.brandPrimary,
                  onRefresh: () async => _refreshOrders(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _OrderCard(
                        order: order,
                        onCancel: () => _openCancelDialog(order),
                        onReviewItem: _openReviewSheet,
                        onReturnRequest: () => _openReturnRequestSheet(order),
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

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onCancel,
    required this.onReviewItem,
    required this.onReturnRequest,
  });

  final OrderModel order;
  final VoidCallback onCancel;
  final ValueChanged<OrderItemModel> onReviewItem;
  final VoidCallback onReturnRequest;

  (Color bg, Color fg) _statusPalette(String status) {
    switch (status.toUpperCase()) {
      case 'CANCELLED':
        return (AppColors.statusDangerSoft, AppColors.statusDanger);
      case 'PENDING':
        return (AppColors.brandGoldSoft, AppColors.brandGoldDark);
      case 'PROCESSING':
      case 'SHIPPED':
        return (AppColors.statusInfoSoft, AppColors.statusInfo);
      default:
        return (AppColors.brandPrimarySoft, AppColors.brandPrimaryDark);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (statusBg, statusFg) = _statusPalette(order.orderStatus);

    return SurfaceCard(
      padding: const EdgeInsets.all(15),
      onTap: () => context.push('/orders/${order.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.brandPrimarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  size: 16,
                  color: AppColors.brandPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  order.shopName ?? 'Gian hàng OCOP',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
              ),
              StatusPill(
                label: order.statusLabel,
                backgroundColor: statusBg,
                foregroundColor: statusFg,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Mã đơn: ${order.orderNo} • ${AppFormatters.formatDateTime(order.createdAt)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const Divider(height: 20),
          ...order.items.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.variantTitle} × ${item.quantity}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppFormatters.formatVnd(item.totalPrice),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      if (order.canReviewItems && !item.isReviewed)
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => onReviewItem(item),
                          child: const Text('Đánh giá'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${order.paymentMethod} • ${order.paymentStatusLabel}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                AppFormatters.formatVnd(order.totalAmount),
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPrimary,
                ),
              ),
            ],
          ),
          if (order.returnRequest != null) ...[
            const SizedBox(height: 10),
            StatusPill(
              label: 'Khiếu nại: ${order.returnRequest!.statusLabel}',
              backgroundColor: AppColors.brandGoldSoft,
              foregroundColor: AppColors.brandGoldDark,
              icon: Icons.assignment_return_outlined,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: () => context.push('/orders/${order.id}'),
                child: const Text('Xem chi tiết'),
              ),
              if (order.canResumePayOs)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: () => context.push(
                    '/checkout/payos',
                    extra: order.toPayOsCheckoutModel(),
                  ),
                  child: const Text('Thanh toán VietQR'),
                ),
              if (order.canCancel)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.statusDanger,
                    side: const BorderSide(color: AppColors.statusDanger),
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: onCancel,
                  child: const Text('Hủy đơn'),
                ),
              if (order.isDelivered && order.returnRequest == null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: onReturnRequest,
                  child: const Text('Khiếu nại / Trả hàng'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
