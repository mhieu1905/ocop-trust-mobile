import 'package:cached_network_image/cached_network_image.dart';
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
import '../data/review_models.dart';
import '../data/reviews_api.dart';

/// Buyer review hub (`/reviews`) with tabs for Pending Reviews and My Reviews.
class MyReviewsScreen extends ConsumerStatefulWidget {
  const MyReviewsScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends ConsumerState<MyReviewsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(pendingReviewsProvider);
    ref.invalidate(myReviewsProvider);
  }

  Future<void> _openCreateReviewSheet(PendingReviewItemModel item) async {
    final contentCtrl = TextEditingController();
    final picker = ImagePicker();
    final uploadedMedia = <UploadedMediaResult>[];
    var rating = 5;
    var isUploading = false;
    var isSubmitting = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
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
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Cảm nhận của bạn về nông sản OCOP',
                        hintText: 'Chất lượng tươi ngon, đóng gói cẩn thận...',
                      ),
                    ),
                    const SizedBox(height: 10),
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
                              } on ApiException catch (err) {
                                setSheetState(() => isUploading = false);
                                if (sheetCtx.mounted) {
                                  ScaffoldMessenger.of(sheetCtx).showSnackBar(
                                    SnackBar(
                                      content: Text(err.message),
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
                                await ref.read(reviewsApiProvider).createReview(
                                      orderItemId: item.orderItemId,
                                      rating: rating,
                                      content: contentCtrl.text,
                                      mediaIds: uploadedMedia
                                          .map((m) => m.id)
                                          .toList(),
                                    );
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop(true);
                                }
                              } on ApiException catch (err) {
                                setSheetState(() => isSubmitting = false);
                                if (sheetCtx.mounted) {
                                  ScaffoldMessenger.of(sheetCtx).showSnackBar(
                                    SnackBar(
                                      content: Text(err.message),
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
      _refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cảm ơn bạn đã gửi đánh giá nông sản!')),
      );
    }
  }

  Future<void> _openEditReviewSheet(MyReviewModel review) async {
    final contentCtrl = TextEditingController(text: review.content ?? '');
    var rating = review.rating;
    var isSubmitting = false;

    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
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
                    const Text(
                      'Chỉnh sửa đánh giá',
                      style: TextStyle(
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
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Nội dung đánh giá',
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              setSheetState(() => isSubmitting = true);
                              try {
                                await ref.read(reviewsApiProvider).updateReview(
                                      reviewId: review.id,
                                      rating: rating,
                                      content: contentCtrl.text,
                                      imageUrls: review.imageUrls,
                                    );
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop(true);
                                }
                              } on ApiException catch (err) {
                                setSheetState(() => isSubmitting = false);
                                if (sheetCtx.mounted) {
                                  ScaffoldMessenger.of(sheetCtx).showSnackBar(
                                    SnackBar(
                                      content: Text(err.message),
                                      backgroundColor: AppColors.statusDanger,
                                    ),
                                  );
                                }
                              }
                            },
                      child: Text(
                        isSubmitting ? 'Đang lưu...' : 'Lưu thay đổi',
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
    if (updated == true && mounted) {
      _refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật đánh giá thành công.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingAsync = ref.watch(pendingReviewsProvider);
    final myReviewsAsync = ref.watch(myReviewsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đánh giá của tôi'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Chờ đánh giá'),
            Tab(text: 'Đã đánh giá'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Pending Reviews
          RefreshIndicator(
            color: AppColors.brandPrimary,
            onRefresh: () async => ref.invalidate(pendingReviewsProvider),
            child: pendingAsync.when(
              loading: () => const CardListSkeleton(itemCount: 3),
              error: (error, _) => ErrorStateView(
                message: error is ApiException
                    ? error.message
                    : 'Không thể tải danh sách chờ đánh giá.',
                onRetry: () => ref.invalidate(pendingReviewsProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.rate_review_outlined,
                    title: 'Không có sản phẩm chờ đánh giá',
                    subtitle:
                        'Khi đơn hàng OCOP hoàn thành, sản phẩm sẽ xuất hiện tại đây để bạn chia sẻ cảm nhận.',
                    actionLabel: 'Xem đơn hàng',
                    onAction: () => context.push('/orders'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: item.imageUrl != null &&
                                        item.imageUrl!.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: item.imageUrl!,
                                        width: 64,
                                        height: 64,
                                        fit: BoxFit.cover,
                                      )
                                    : Container(
                                        width: 64,
                                        height: 64,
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
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${item.variantTitle} • SL: ${item.quantity}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Đơn ${item.orderNo} • ${AppFormatters.formatVnd(item.totalPrice)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.brandPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                  ),
                                  onPressed: () =>
                                      context.push('/orders/${item.orderId}'),
                                  child: const Text('Xem đơn'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                  ),
                                  onPressed: () => _openCreateReviewSheet(item),
                                  icon: const Icon(
                                    Icons.star_outline_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Viết đánh giá'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          // Tab 2: My Authored Reviews
          RefreshIndicator(
            color: AppColors.brandPrimary,
            onRefresh: () async => ref.invalidate(myReviewsProvider),
            child: myReviewsAsync.when(
              loading: () => const CardListSkeleton(itemCount: 3),
              error: (error, _) => ErrorStateView(
                message: error is ApiException
                    ? error.message
                    : 'Không thể tải danh sách đánh giá đã viết.',
                onRetry: () => ref.invalidate(myReviewsProvider),
              ),
              data: (reviews) {
                if (reviews.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.reviews_outlined,
                    title: 'Bạn chưa viết đánh giá nào',
                    subtitle:
                        'Hãy đánh giá các nông sản OCOP đã mua để giúp cộng đồng chọn đặc sản chuẩn gốc.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: reviews.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final review = reviews[index];
                    return SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Row(
                                children: List.generate(
                                  5,
                                  (i) => Icon(
                                    i < review.rating
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    color: AppColors.brandGold,
                                    size: 18,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppFormatters.formatDate(review.createdAt),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const Spacer(),
                              if (review.canEdit)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    minimumSize: Size.zero,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                  onPressed: () => _openEditReviewSheet(review),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Sửa',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                            ],
                          ),
                          if (review.productName != null &&
                              review.productName!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () =>
                                  context.push('/products/${review.productId}'),
                              child: Text(
                                review.productName!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: AppColors.brandPrimary,
                                ),
                              ),
                            ),
                          ],
                          if (review.content != null &&
                              review.content!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              review.content!,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                          ],
                          if (review.imageUrls.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 68,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: review.imageUrls.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (_, i) => ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: CachedNetworkImage(
                                    imageUrl: review.imageUrls[i],
                                    width: 68,
                                    height: 68,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (review.sellerReply != null &&
                              review.sellerReply!.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.brandPrimaryTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Phản hồi của Hợp tác xã:',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.brandPrimaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    review.sellerReply!,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                          ],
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
