import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_page.dart';
import '../../../core/network/paginated_list_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import 'chat_models.dart';

/// Buyer <-> Seller Chat API wired to `/conversations/*`.
class ChatApi {
  ChatApi(this._apiClient);

  final ApiClient _apiClient;

  Future<ChatConversationModel> startOrGetConversation({
    required String shopId,
  }) async {
    final response = await _apiClient.post<ChatConversationModel>(
      '/conversations',
      data: <String, dynamic>{'shopId': shopId},
      parser: (raw) => ChatConversationModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ApiPage<ChatConversationModel>> listConversations({
    String role = 'buyer',
    int page = 1,
    int limit = 30,
  }) async {
    final response = await _apiClient.get<List<ChatConversationModel>>(
      '/conversations',
      queryParameters: <String, dynamic>{
        'role': role,
        'page': page,
        'limit': limit,
      },
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(ChatConversationModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ChatConversationModel.fromJson)
              .toList();
        }
        return const <ChatConversationModel>[];
      },
    );
    return apiPageFromEnvelope(response, page: page, limit: limit);
  }

  Future<int> getUnreadCount() async {
    final response = await _apiClient.get<int>(
      '/conversations/unread-count',
      parser: (raw) {
        if (raw is Map<String, dynamic>) {
          return (raw['unreadCount'] as num?)?.toInt() ?? 0;
        }
        return (raw as num?)?.toInt() ?? 0;
      },
    );
    return response.data;
  }

  Future<ApiPage<ChatMessageModel>> getMessages(
    String conversationId, {
    int page = 1,
    int limit = 50,
    String? after,
  }) async {
    final response = await _apiClient.get<List<ChatMessageModel>>(
      '/conversations/$conversationId/messages',
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
        if (after != null && after.isNotEmpty) 'after': after,
      },
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(ChatMessageModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ChatMessageModel.fromJson)
              .toList();
        }
        return const <ChatMessageModel>[];
      },
    );
    return apiPageFromEnvelope(response, page: page, limit: limit);
  }

  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    String? content,
    List<String>? mediaIds,
    String? contextProductId,
    String? contextOrderId,
  }) async {
    final response = await _apiClient.post<ChatMessageModel>(
      '/conversations/$conversationId/messages',
      data: <String, dynamic>{
        if (content != null && content.trim().isNotEmpty)
          'content': content.trim(),
        if (mediaIds != null && mediaIds.isNotEmpty) 'mediaIds': mediaIds,
        if (contextProductId != null && contextProductId.isNotEmpty)
          'contextProductId': contextProductId,
        if (contextOrderId != null && contextOrderId.isNotEmpty)
          'contextOrderId': contextOrderId,
      },
      parser: (raw) => ChatMessageModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<void> markAsRead(String conversationId) async {
    await _apiClient.patch<Object?>(
      '/conversations/$conversationId/read',
      parser: (raw) => raw,
    );
  }
}

final chatApiProvider = Provider<ChatApi>((ref) {
  return ChatApi(ref.watch(apiClientProvider));
});

final _conversationsByRoleProvider = AsyncNotifierProvider.autoDispose.family<
    PaginatedListController<ChatConversationModel, String>,
    PaginatedList<ChatConversationModel>,
    String>(
  () => PaginatedListController(
    (ref, role) {
      final userId =
          ref.watch(authControllerProvider.select((auth) => auth.user?.id));
      if (userId == null) return null;
      final api = ref.watch(chatApiProvider);
      return (page) => api.listConversations(page: page, role: role);
    },
    (conversation) => conversation.id,
  ),
);

final chatConversationsProvider = _conversationsByRoleProvider('buyer');

final unreadChatCountProvider = FutureProvider<int>((ref) async {
  final auth = ref.watch(authControllerProvider);
  if (!auth.isAuthenticated) {
    return 0;
  }
  try {
    return await ref.watch(chatApiProvider).getUnreadCount();
  } catch (_) {
    return 0;
  }
});
