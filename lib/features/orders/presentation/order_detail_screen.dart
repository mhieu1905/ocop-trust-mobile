import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/media/media_upload_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/ocop_star_badge.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../chat/presentation/chat_navigation_helper.dart';
import '../data/order_models.dart';
import '../data/orders_api.dart';
import '../../reviews/presentation/widgets/review_rating_selector.dart';

String _orderErrorMessage(ApiException error, String fallback) {
  return switch (error.errorCode) {
    'ORDER_NOT_FOUND' => 'Không tìm thấy đơn hàng.',
    'ORDER_CANNOT_BE_CANCELLED' =>
      'Không thể hủy đơn hàng ở trạng thái hiện tại.',
    'ORDER_STATUS_CHANGED' =>
      'Trạng thái đơn hàng đã thay đổi. Vui lòng tải lại đơn hàng.',
    'ORDER_ITEM_ALREADY_REVIEWED' => 'Bạn đã đánh giá sản phẩm này.',
    'RETURN_REQUEST_ALREADY_EXISTS' => 'Đơn hàng đã có yêu cầu đang xử lý.',
    'RETURN_WINDOW_EXPIRED' => 'Đơn hàng đã quá thời hạn yêu cầu trả hàng.',
    'INVALID_REFUND_AMOUNT' => 'Số tiền hoàn không hợp lệ.',
    'BANK_ACCOUNT_REQUIRED' =>
      'Vui lòng cung cấp thông tin tài khoản ngân hàng để nhận tiền hoàn.',
    _ => switch (error.statusCode) {
        401 => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        403 => 'Bạn không có quyền thực hiện thao tác này.',
        _ => fallback,
      },
  };
}

/// Comprehensive Buyer Order Lifecycle Center (`/orders/:id`) wired to
/// `GET /orders/:id`, `GET /orders/:id/tracking`, `PATCH /orders/:id/complete`,
/// `PATCH /orders/:id/cancel`, `GET /orders/:id/invoice`, `POST /reviews`,
/// and full 3-party Return/Refund dispute endpoints.
class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.requestReturnOnOpen = false,
  });

  final String orderId;
  final bool requestReturnOnOpen;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _isCompleting = false;
  bool _isDownloadingInvoice = false;
  bool _isMutatingReturn = false;

  bool _handledReturnEntry = false;

  void _refreshAll() {
    ref.invalidate(orderDetailProvider(widget.orderId));
    ref.invalidate(orderTrackingProvider(widget.orderId));
    ref.invalidate(myOrdersProvider(null));
    ref.invalidate(myReturnRequestsProvider);
    ref.invalidate(myReturnRequestProvider);
  }

  Future<void> _openSafeExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể mở liên kết trình duyệt.')),
      );
    }
  }

  Future<void> _confirmReceipt(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận đã nhận hàng'),
        content: const Text(
          'Bạn xác nhận đã nhận đủ nông sản OCOP nguyên vẹn và hài lòng với chất lượng? Sau khi hoàn thành, bạn có thể đánh giá sản phẩm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Chưa'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Đã nhận được hàng'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    await HapticFeedback.mediumImpact();
    setState(() => _isCompleting = true);
    try {
      await ref.read(ordersApiProvider).completeOrder(order.id);
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Đã xác nhận hoàn thành đơn hàng! Bạn có thể đánh giá sản phẩm ngay.',
            ),
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _orderErrorMessage(
                error,
                'Không thể xác nhận đã nhận hàng.',
              ),
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCompleting = false);
      }
    }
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
                          hintText: 'VD: Muốn đổi địa chỉ nhận hàng...',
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
                                  content: Text(
                                    _orderErrorMessage(
                                      error,
                                      'Không thể hủy đơn hàng.',
                                    ),
                                  ),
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
      _refreshAll();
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
                    ReviewRatingSelector(
                      rating: rating,
                      onChanged: (star) => setSheetState(() => rating = star),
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
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        _orderErrorMessage(
                                          error,
                                          'Không thể tải ảnh đánh giá.',
                                        ),
                                      ),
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
                          : const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: Text('Thêm ảnh thực tế (${uploadedMedia.length}/5)'),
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
                                      content: Text(
                                        _orderErrorMessage(
                                          error,
                                          'Không thể gửi đánh giá.',
                                        ),
                                      ),
                                      backgroundColor: AppColors.statusDanger,
                                    ),
                                  );
                                }
                              }
                            },
                      child: Text(isSubmitting ? 'Đang gửi...' : 'Gửi đánh giá'),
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
      _refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cảm ơn bạn đã gửi đánh giá!')),
      );
    }
  }

  Future<void> _openCreateReturnSheet(OrderModel order) async {
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController(
      text: order.totalAmount.toInt().toString(),
    );
    final bankNameCtrl = TextEditingController();
    final bankAccCtrl = TextEditingController();
    final bankHolderCtrl = TextEditingController();
    final picker = ImagePicker();
    String requestType = 'REFUND_ONLY';
    String reason = 'DAMAGED_PRODUCT';
    final uploadedMedia = <UploadedMediaResult>[];
    bool isUploading = false;
    bool isSubmitting = false;

    final submitted = await showModalBottomSheet<ReturnRequestSummaryModel>(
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
                            'Hoàn tiền không trả hàng (nông sản tươi hỏng)',
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'RETURN_AND_REFUND',
                          child: Text('Gửi trả hàng & Hoàn tiền'),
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
                    const SizedBox(height: 10),
                    const Text(
                      'Tài khoản nhận hoàn tiền (bỏ trống nếu đã lưu trong Hồ sơ):',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: bankNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên ngân hàng',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: bankAccCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Số tài khoản',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: bankHolderCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên chủ tài khoản',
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
                                      content: Text(
                                        _orderErrorMessage(
                                          error,
                                          'Không thể tải ảnh bằng chứng.',
                                        ),
                                      ),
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
                                final request = await ref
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
                                      bankName: bankNameCtrl.text,
                                      bankAccountNumber: bankAccCtrl.text,
                                      bankAccountName: bankHolderCtrl.text,
                                    );
                                if (context.mounted) {
                                  Navigator.of(context).pop(request);
                                }
                              } on ApiException catch (error) {
                                setSheetState(() => isSubmitting = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        _orderErrorMessage(
                                          error,
                                          'Không thể gửi yêu cầu khiếu nại hoặc hoàn tiền.',
                                        ),
                                      ),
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
    bankNameCtrl.dispose();
    bankAccCtrl.dispose();
    bankHolderCtrl.dispose();

    if (submitted != null && mounted) {
      _refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi yêu cầu khiếu nại / hoàn tiền.')),
      );
      if (submitted.id.isNotEmpty) {
        await context.push('/return-requests/${submitted.id}');
        if (mounted) _refreshAll();
      }
    }
  }

  Future<void> _handleWithdrawReturn(ReturnRequestSummaryModel req) async {
    setState(() => _isMutatingReturn = true);
    try {
      await ref.read(ordersApiProvider).cancelReturnRequest(req.id);
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã rút yêu cầu khiếu nại.')),
        );
      }
    } on ApiException catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _orderErrorMessage(
                err,
                'Không thể rút yêu cầu khiếu nại.',
              ),
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isMutatingReturn = false);
      }
    }
  }

  Future<void> _handleEscalateReturn(ReturnRequestSummaryModel req) async {
    setState(() => _isMutatingReturn = true);
    try {
      await ref.read(ordersApiProvider).escalateReturnRequest(req.id);
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Đã gửi yêu cầu phân xử lên Quản trị viên sàn OCOP-Trust.',
            ),
          ),
        );
      }
    } on ApiException catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _orderErrorMessage(
                err,
                'Không thể gửi yêu cầu phân xử.',
              ),
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isMutatingReturn = false);
      }
    }
  }

  Future<void> _openSubmitReturnShipmentDialog(
    ReturnRequestSummaryModel req,
  ) async {
    final codeCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        bool saving = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Cập nhật mã vận đơn trả hàng'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mã vận đơn gửi trả *',
                        hintText: 'VD: VTP-RET-889900',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Vui lòng nhập mã vận đơn'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: urlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Link tra cứu bưu cục (tùy chọn)',
                        hintText: 'https://...',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.of(ctx).pop(false),
                  child: const Text('Hủy'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }
                          setDialogState(() => saving = true);
                          try {
                            await ref
                                .read(ordersApiProvider)
                                .submitReturnShipment(
                                  req.id,
                                  returnShippingCode: codeCtrl.text,
                                  returnTrackingUrl: urlCtrl.text,
                                );
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop(true);
                            }
                          } on ApiException catch (err) {
                            setDialogState(() => saving = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _orderErrorMessage(
                                      err,
                                      'Không thể cập nhật mã vận đơn gửi trả.',
                                    ),
                                  ),
                                  backgroundColor: AppColors.statusDanger,
                                ),
                              );
                            }
                          }
                        },
                  child: Text(saving ? 'Đang lưu...' : 'Gửi mã vận đơn'),
                ),
              ],
            );
          },
        );
      },
    );

    codeCtrl.dispose();
    urlCtrl.dispose();

    if (submitted == true && mounted) {
      _refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật thông tin gửi trả hàng.')),
      );
    }
  }

  Future<void> _downloadPdfInvoice(OrderModel order) async {
    await HapticFeedback.selectionClick();
    setState(() => _isDownloadingInvoice = true);
    try {
      final saved = await ref.read(ordersApiProvider).downloadOrderInvoice(
            order.id,
            orderNo: order.orderNo,
          );
      if (!mounted) {
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        builder: (sheetCtx) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.brandPrimarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: AppColors.brandPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Đã tải Hóa đơn điện tử PDF A4',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${saved.filename} • ${AppFormatters.formatFileSize(saved.sizeBytes)}',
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
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCanvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đơn hàng: ${order.orderNo} (${order.shopName ?? 'Gian hàng OCOP'})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tổng thanh toán: ${AppFormatters.formatVnd(order.totalAmount)} • ${order.paymentStatusLabel}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Vị trí lưu an toàn: ${saved.filePath}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: saved.filePath),
                          );
                          if (sheetCtx.mounted) {
                            Navigator.of(sheetCtx).pop();
                          }
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content:
                                    Text('Đã sao chép đường dẫn tệp PDF.'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Chép đường dẫn'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: const Text('Hoàn tất'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    } on ApiException catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _orderErrorMessage(
                err,
                'Không thể tải hóa đơn.',
              ),
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloadingInvoice = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(orderDetailProvider(widget.orderId));
    final trackingAsync = ref.watch(orderTrackingProvider(widget.orderId));

    return detailAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết đơn hàng')),
        body: const LoadingStateView(
          message: 'Đang tải thông tin đơn hàng & vận đơn...',
        ),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết đơn hàng')),
        body: ErrorStateView(
          message: error is ApiException
              ? _orderErrorMessage(error, 'Không thể tải thông tin đơn hàng.')
              : 'Không thể tải thông tin đơn hàng.',
          onRetry: _refreshAll,
        ),
      ),
      data: (order) {
        if (widget.requestReturnOnOpen && !_handledReturnEntry) {
          _handledReturnEntry = true;
          if (order.canCreateReturnRequest) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _openCreateReturnSheet(order);
            });
          }
        }

        final hasBottomBar = order.canCancel ||
            order.canConfirmReceipt ||
            order.canCreateReturnRequest;

        return Scaffold(
          backgroundColor: AppColors.surfaceCanvas,
          appBar: AppBar(
            title: Text('Đơn ${order.orderNo}'),
            actions: [
              if (order.shopId.isNotEmpty)
                IconButton(
                  tooltip: 'Nhắn tin với gian hàng',
                  onPressed: () => openShopChat(
                    context: context,
                    ref: ref,
                    shopId: order.shopId,
                    shopName: order.shopName,
                    contextOrderId: order.id,
                    contextOrderNo: order.orderNo,
                  ),
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                ),
              if (order.canDownloadInvoice)
                IconButton(
                  tooltip: 'Tải hóa đơn PDF A4',
                  onPressed: _isDownloadingInvoice
                      ? null
                      : () => _downloadPdfInvoice(order),
                  icon: _isDownloadingInvoice
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined),
                ),
            ],
          ),
          body: RefreshIndicator(
            color: AppColors.brandPrimary,
            onRefresh: () async {
              _refreshAll();
              await ref.read(orderDetailProvider(widget.orderId).future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                // 1. 6-step Order Lifecycle Stepper
                _OrderLifecycleStepperCard(order: order),

                if (order.isPreOrder) ...[
                  const SizedBox(height: 14),
                  SurfaceCard(
                    color: AppColors.brandGoldSoft,
                    borderColor: AppColors.brandGold.withValues(alpha: 0.45),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 18,
                              color: AppColors.brandGoldDark,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Đơn hàng Đặt trước (chuẩn bị tối đa ${order.preOrderLeadDays ?? 2} ngày)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppColors.brandGoldDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.expectedShipDate != null
                              ? 'Ngày dự kiến Hợp tác xã bàn giao vận chuyển: ${order.expectedShipDate}.'
                              : 'Hợp tác xã đang chuẩn bị nông sản theo lịch đặt trước của bạn.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 2. PayOS VietQR Resume Banner
                if (order.canResumePayOs) ...[
                  const SizedBox(height: 14),
                  SurfaceCard(
                    color: AppColors.brandGoldTint,
                    borderColor: AppColors.brandGold.withValues(alpha: 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.qr_code_2_rounded,
                              color: AppColors.brandGoldDark,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Đơn hàng đang chờ thanh toán VietQR PayOS',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: AppColors.brandGoldDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          order.payOsExpiresAt != null
                              ? 'Vui lòng hoàn tất chuyển khoản trước ${AppFormatters.formatDateTime(order.payOsExpiresAt!)} để tránh tự động hủy đơn.'
                              : 'Quét mã VietQR ngân hàng để hệ thống xác nhận thanh toán tự động.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () async {
                            await context.push(
                              '/checkout/payos',
                              extra: order.toPayOsCheckoutModel(),
                            );
                            if (mounted) {
                              _refreshAll();
                            }
                          },
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: Text(
                            'Tiếp tục thanh toán ${AppFormatters.formatVnd(order.totalAmount)}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 3. ViettelPost Shipment Tracking Timeline
                if (!order.isCancelled ||
                    (order.shippingOrderCode?.trim().isNotEmpty ?? false)) ...[
                  const SizedBox(height: 14),
                  _ViettelPostTrackingCard(
                    order: order,
                    trackingAsync: trackingAsync,
                    onOpenExternalUrl: _openSafeExternalUrl,
                    onRetryTracking: () =>
                        ref.invalidate(orderTrackingProvider(order.id)),
                  ),
                ],

                // 4. Delivery Recipient Snapshot
                if (order.shippingAddressSnapshot != null) ...[
                  const SizedBox(height: 14),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 19,
                              color: AppColors.brandPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Địa chỉ nhận hàng',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${order.shippingAddressSnapshot!.recipientName} • ${order.shippingAddressSnapshot!.phone}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.shippingAddressSnapshot!.fullAddress,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 5. Shop & Order Items with Batch Blockchain Traceability
                const SizedBox(height: 14),
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: order.shopId.isNotEmpty
                            ? () => context.push('/shops/${order.shopId}')
                            : null,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppColors.brandPrimarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.storefront_rounded,
                                size: 17,
                                color: AppColors.brandPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                order.shopName ?? 'Gian hàng OCOP',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 22),
                      ...order.items.map((item) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      onTap: item.productId.isNotEmpty
                                          ? () => context.push(
                                                '/products/${item.productId}',
                                              )
                                          : null,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (item.ocopStarLevel != null) ...[
                                            OcopStarBadge(
                                              stars: item.ocopStarLevel!,
                                            ),
                                            const SizedBox(height: 4),
                                          ],
                                          Text(
                                            item.productName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${item.variantTitle} × ${item.quantity}',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        AppFormatters.formatVnd(item.totalPrice),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      if (order.canReviewItems) ...[
                                        const SizedBox(height: 6),
                                        if (item.isReviewed)
                                          const StatusPill(
                                            label: 'Đã đánh giá',
                                            backgroundColor:
                                                AppColors.brandPrimarySoft,
                                            foregroundColor:
                                                AppColors.brandPrimaryDark,
                                            icon: Icons.check_rounded,
                                          )
                                        else
                                          FilledButton.tonalIcon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.brandGoldSoft,
                                              foregroundColor:
                                                  AppColors.brandGoldDark,
                                              minimumSize: const Size(0, 30),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                              ),
                                            ),
                                            onPressed: () =>
                                                _openReviewSheet(item),
                                            icon: const Icon(
                                              Icons.star_rounded,
                                              size: 14,
                                            ),
                                            label: const Text(
                                              'Đánh giá',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                              if (item.hasBatchTraceability ||
                                  item.hasProductTraceability) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (item.hasBatchTraceability)
                                      InkWell(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        onTap: () => context.push(
                                          '/traceability/batch/${item.batchHashSnapshot}',
                                        ),
                                        child: StatusPill(
                                          label:
                                              'Lô ${item.batchCodeSnapshot ?? 'OCOP'} • Truy xuất Blockchain',
                                          backgroundColor:
                                              AppColors.brandPrimaryTint,
                                          foregroundColor:
                                              AppColors.brandPrimaryDark,
                                          borderColor: AppColors.brandPrimary
                                              .withValues(alpha: 0.3),
                                          icon: Icons.qr_code_2_rounded,
                                        ),
                                      ),
                                    if (item.hasProductTraceability)
                                      InkWell(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        onTap: () => context.push(
                                          '/traceability/${item.traceabilityHashSnapshot}',
                                        ),
                                        child: const StatusPill(
                                          label: 'Chứng thư SHA-256',
                                          backgroundColor:
                                              AppColors.surfaceCanvas,
                                          foregroundColor:
                                              AppColors.textSecondary,
                                          borderColor: AppColors.borderSubtle,
                                          icon: Icons.verified_user_outlined,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),

                // 6. 3-Party Return / Refund Dispute Panel
                if (order.returnRequest != null) ...[
                  const SizedBox(height: 14),
                  _ReturnRequestPanel(
                    returnRequest: order.returnRequest!,
                    isMutating: _isMutatingReturn,
                    onWithdraw: () =>
                        _handleWithdrawReturn(order.returnRequest!),
                    onSubmitShipment: () =>
                        _openSubmitReturnShipmentDialog(order.returnRequest!),
                    onEscalate: () =>
                        _handleEscalateReturn(order.returnRequest!),
                  ),
                ],

                // 7. Payment Breakdown & Electronic Invoice PDF
                const SizedBox(height: 14),
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 19,
                            color: AppColors.brandPrimary,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Thanh toán & Chứng từ',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _PaymentLine(
                        label: 'Phương thức',
                        value:
                            '${order.paymentMethod} • ${order.paymentStatusLabel}',
                      ),
                      const SizedBox(height: 6),
                      _PaymentLine(
                        label: 'Tổng tiền hàng',
                        value: AppFormatters.formatVnd(order.subtotal),
                      ),
                      const SizedBox(height: 6),
                      _PaymentLine(
                        label: 'Phí vận chuyển',
                        value: AppFormatters.formatVnd(order.shippingFee),
                      ),
                      if (order.productDiscountAmount > 0) ...[
                        const SizedBox(height: 6),
                        _PaymentLine(
                          label:
                              'Giảm tiền hàng${order.voucherCode != null ? ' (${order.voucherCode})' : ''}',
                          value:
                              '-${AppFormatters.formatVnd(order.productDiscountAmount)}',
                          valueColor: AppColors.brandPrimary,
                        ),
                      ],
                      if (order.shippingDiscountAmount > 0) ...[
                        const SizedBox(height: 6),
                        _PaymentLine(
                          label:
                              'Giảm phí vận chuyển${order.voucherCode != null ? ' (${order.voucherCode})' : ''}',
                          value:
                              '-${AppFormatters.formatVnd(order.shippingDiscountAmount)}',
                          valueColor: AppColors.brandPrimary,
                        ),
                      ],
                      const Divider(height: 20),
                      _PaymentLine(
                        label: 'Thành tiền',
                        value: AppFormatters.formatVnd(order.totalAmount),
                        isBold: true,
                      ),
                      if (order.bankAccountNumber != null &&
                          order.bankAccountNumber!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'TK nhận hoàn tiền: ${order.bankName ?? ''} • ${AppFormatters.maskBankAccount(order.bankAccountNumber!)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (order.canDownloadInvoice) ...[
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _isDownloadingInvoice
                              ? null
                              : () => _downloadPdfInvoice(order),
                          icon: _isDownloadingInvoice
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 18,
                                ),
                          label: Text(
                            _isDownloadingInvoice
                                ? 'Đang kết xuất PDF...'
                                : 'Tải Hóa đơn điện tử PDF A4',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: !hasBottomBar
              ? null
              : Container(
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
                          if (order.canCancel)
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.statusDanger,
                                  side: const BorderSide(
                                    color: AppColors.statusDanger,
                                  ),
                                ),
                                onPressed: () => _openCancelDialog(order),
                                child: const Text('Hủy đơn hàng'),
                              ),
                            ),
                          if (order.canCreateReturnRequest) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _openCreateReturnSheet(order),
                                child: const Text('Khiếu nại / Trả hàng'),
                              ),
                            ),
                            if (order.canConfirmReceipt)
                              const SizedBox(width: 10),
                          ],
                          if (order.canConfirmReceipt)
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _isCompleting
                                    ? null
                                    : () => _confirmReceipt(order),
                                child: Text(
                                  _isCompleting
                                      ? 'Đang xử lý...'
                                      : 'Đã nhận được hàng',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _OrderLifecycleStepperCard extends StatelessWidget {
  const _OrderLifecycleStepperCard({required this.order});

  final OrderModel order;

  static const List<(String, String)> _steps = <(String, String)>[
    ('PENDING', 'Đặt hàng'),
    ('CONFIRMED', 'Xác nhận'),
    ('PROCESSING', 'Chờ lấy'),
    ('SHIPPED', 'Đang giao'),
    ('DELIVERED', 'Đã giao'),
    ('COMPLETED', 'Hoàn thành'),
  ];

  int _currentIndex(String status) {
    for (var i = 0; i < _steps.length; i++) {
      if (_steps[i].$1 == status) {
        return i;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    if (order.isCancelled) {
      final reasonLabel = order.cancelledReasonLabel;
      return SurfaceCard(
        color: AppColors.statusDangerSoft.withValues(alpha: 0.6),
        borderColor: AppColors.statusDanger.withValues(alpha: 0.35),
        child: Row(
          children: [
            const Icon(Icons.cancel_rounded, color: AppColors.statusDanger),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Đơn hàng đã hủy',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppColors.statusDanger,
                    ),
                  ),
                  if (reasonLabel != null)
                    Text(
                      'Lý do: $reasonLabel',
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
      );
    }

    final current = _currentIndex(order.orderStatus);

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                order.statusLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPrimary,
                ),
              ),
              Text(
                AppFormatters.formatDateTime(order.createdAt),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(_steps.length, (index) {
              final reached = index <= current;
              return Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 2.5,
                            color: index == 0
                                ? Colors.transparent
                                : (reached
                                    ? AppColors.brandPrimary
                                    : AppColors.borderSubtle),
                          ),
                        ),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: reached
                                ? AppColors.brandPrimary
                                : AppColors.surfaceMuted,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            reached ? Icons.check_rounded : Icons.circle,
                            size: reached ? 13 : 6,
                            color:
                                reached ? Colors.white : AppColors.textMuted,
                          ),
                        ),
                        Expanded(
                          child: Container(
                            height: 2.5,
                            color: index == _steps.length - 1
                                ? Colors.transparent
                                : (index < current
                                    ? AppColors.brandPrimary
                                    : AppColors.borderSubtle),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _steps[index].$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight:
                            reached ? FontWeight.w700 : FontWeight.w500,
                        color: reached
                            ? AppColors.brandPrimaryDark
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _ViettelPostTrackingCard extends StatelessWidget {
  const _ViettelPostTrackingCard({
    required this.order,
    required this.trackingAsync,
    required this.onOpenExternalUrl,
    required this.onRetryTracking,
  });

  final OrderModel order;
  final AsyncValue<List<ShipmentTrackingEventModel>> trackingAsync;
  final ValueChanged<String> onOpenExternalUrl;
  final VoidCallback onRetryTracking;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                size: 19,
                color: AppColors.brandPrimary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Hành trình vận đơn ViettelPost',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (order.shippingOrderCode != null &&
                  order.shippingOrderCode!.isNotEmpty)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: order.shippingOrderCode!),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã sao chép mã vận đơn')),
                      );
                    }
                  },
                  child: StatusPill(
                    label: order.shippingOrderCode!,
                    backgroundColor: AppColors.brandPrimaryTint,
                    foregroundColor: AppColors.brandPrimaryDark,
                    icon: Icons.copy_rounded,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          trackingAsync.when(
            skipLoadingOnRefresh: false,
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Đang đồng bộ hành trình giao hàng...',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              ),
            ),
            error: (_, __) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chưa thể tải chi tiết hành trình vận đơn.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                TextButton(
                  onPressed: onRetryTracking,
                  child: const Text('Thử lại'),
                ),
              ],
            ),
            data: (events) {
              if (events.isEmpty) {
                return Text(
                  order.shippingOrderCode != null
                      ? 'Vận đơn ${order.shippingOrderCode} đã khởi tạo, đang chờ bưu cục ViettelPost cập nhật trạm đầu tiên.'
                      : 'Gian hàng đang chuẩn bị đóng gói để bàn giao cho bưu cục ViettelPost.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                );
              }

              return Column(
                children: List.generate(events.length, (idx) {
                  final ev = events[idx];
                  final isFirst = idx == 0;
                  final isLast = idx == events.length - 1;
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.only(top: 4),
                              decoration: BoxDecoration(
                                color: isFirst
                                    ? AppColors.brandPrimary
                                    : AppColors.borderSubtle,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (!isLast)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: AppColors.borderSubtle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding:
                                EdgeInsets.only(bottom: isLast ? 0 : 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ev.statusName ?? 'Trạng thái #${ev.statusCode}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isFirst
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isFirst
                                        ? AppColors.brandPrimaryDark
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                if (ev.note != null &&
                                    ev.note!.trim().isNotEmpty)
                                  Text(
                                    ev.note!,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                if (ev.locationName != null &&
                                    ev.locationName!.trim().isNotEmpty)
                                  Text(
                                    'Bưu cục: ${ev.locationName}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                if (ev.eventAt != null)
                                  Text(
                                    AppFormatters.formatDateTime(ev.eventAt!),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              );
            },
          ),
          if (order.shippingTrackingUrl != null &&
              order.shippingTrackingUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => onOpenExternalUrl(order.shippingTrackingUrl!),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Tra cứu trên cổng vận chuyển'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReturnRequestPanel extends StatelessWidget {
  const _ReturnRequestPanel({
    required this.returnRequest,
    required this.isMutating,
    required this.onWithdraw,
    required this.onSubmitShipment,
    required this.onEscalate,
  });

  final ReturnRequestSummaryModel returnRequest;
  final bool isMutating;
  final VoidCallback onWithdraw;
  final VoidCallback onSubmitShipment;
  final VoidCallback onEscalate;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      color: AppColors.brandGoldTint,
      borderColor: AppColors.brandGold.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.assignment_return_outlined,
                color: AppColors.brandGoldDark,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Hồ sơ Khiếu nại / Hoàn tiền',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              StatusPill(
                label: returnRequest.statusLabel,
                backgroundColor: AppColors.brandGoldSoft,
                foregroundColor: AppColors.brandGoldDark,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${returnRequest.requestTypeLabel} • ${returnRequest.reasonLabel}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          if (returnRequest.requestedAmount > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Số tiền yêu cầu hoàn: ${AppFormatters.formatVnd(returnRequest.refundAmount ?? returnRequest.requestedAmount)}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.brandPrimaryDark,
              ),
            ),
          ],
          if (returnRequest.description != null &&
              returnRequest.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Mô tả: ${returnRequest.description}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (returnRequest.bankAccountNumber != null &&
              returnRequest.bankAccountNumber!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'TK nhận hoàn: ${returnRequest.bankName ?? ''} • ${AppFormatters.maskBankAccount(returnRequest.bankAccountNumber!)}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (returnRequest.returnShippingCode != null &&
              returnRequest.returnShippingCode!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Mã vận đơn trả hàng: ${returnRequest.returnShippingCode}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (returnRequest.sellerNote != null &&
              returnRequest.sellerNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Phản hồi từ Shop: ${returnRequest.sellerNote}',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ],
          if (returnRequest.adminNote != null &&
              returnRequest.adminNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Phán quyết từ Trọng tài Sàn: ${returnRequest.adminNote}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (returnRequest.evidenceUrls.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: returnRequest.evidenceUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: returnRequest.evidenceUrls[idx],
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                    ),
                  );
                },
              ),
            ),
          ],
          if (returnRequest.canCancel ||
              returnRequest.canSubmitShipment ||
              returnRequest.canEscalate) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (returnRequest.canCancel)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                    ),
                    onPressed: isMutating ? null : onWithdraw,
                    child: const Text('Rút yêu cầu khiếu nại'),
                  ),
                if (returnRequest.canSubmitShipment)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                    ),
                    onPressed: isMutating ? null : onSubmitShipment,
                    icon: const Icon(Icons.local_shipping_outlined, size: 17),
                    label: const Text('Nhập mã vận đơn trả hàng'),
                  ),
                if (returnRequest.canEscalate)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.statusDanger,
                      minimumSize: const Size(0, 38),
                    ),
                    onPressed: isMutating ? null : onEscalate,
                    icon: const Icon(Icons.gavel_rounded, size: 17),
                    label: const Text('Khiếu nại lên Sàn trọng tài'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentLine extends StatelessWidget {
  const _PaymentLine({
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
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 15 : 13,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
              color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 17.5 : 13.5,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ??
                (isBold ? AppColors.brandPrimary : AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}
