import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'review_models.dart';

/// Buyer review management API wired to `/me/reviews*` and `/reviews*`.
class ReviewsApi {
  ReviewsApi(this._apiClient);

  final ApiClient _apiClient;

  Future<List<PendingReviewItemModel>> getPendingReviews({
    int page = 1,
    int limit = 30,
  }) async {
    final response = await _apiClient.get<List<PendingReviewItemModel>>(
      '/me/reviews/pending',
      queryParameters: <String, dynamic>{'page': page, 'limit': limit},
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(PendingReviewItemModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(PendingReviewItemModel.fromJson)
              .toList();
        }
        return const <PendingReviewItemModel>[];
      },
    );
    return response.data;
  }

  Future<List<MyReviewModel>> getMyReviews({
    int page = 1,
    int limit = 30,
  }) async {
    final response = await _apiClient.get<List<MyReviewModel>>(
      '/me/reviews',
      queryParameters: <String, dynamic>{'page': page, 'limit': limit},
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(MyReviewModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(MyReviewModel.fromJson)
              .toList();
        }
        return const <MyReviewModel>[];
      },
    );
    return response.data;
  }

  Future<void> createReview({
    required String orderItemId,
    required int rating,
    String? content,
    List<String>? mediaIds,
  }) async {
    await _apiClient.post<Object?>(
      '/reviews',
      data: <String, dynamic>{
        'orderItemId': orderItemId,
        'rating': rating,
        if (content != null && content.trim().isNotEmpty)
          'content': content.trim(),
        if (mediaIds != null && mediaIds.isNotEmpty) 'mediaIds': mediaIds,
      },
      parser: (raw) => raw,
    );
  }

  Future<void> updateReview({
    required String reviewId,
    required int rating,
    String? content,
    List<String>? imageUrls,
  }) async {
    await _apiClient.patch<Object?>(
      '/reviews/$reviewId',
      data: <String, dynamic>{
        'rating': rating,
        if (content != null) 'content': content.trim(),
        if (imageUrls != null) 'imageUrls': imageUrls,
      },
      parser: (raw) => raw,
    );
  }
}

final reviewsApiProvider = Provider<ReviewsApi>((ref) {
  return ReviewsApi(ref.watch(apiClientProvider));
});

final pendingReviewsProvider =
    FutureProvider<List<PendingReviewItemModel>>((ref) async {
  return ref.watch(reviewsApiProvider).getPendingReviews();
});

final myReviewsProvider = FutureProvider<List<MyReviewModel>>((ref) async {
  return ref.watch(reviewsApiProvider).getMyReviews();
});
