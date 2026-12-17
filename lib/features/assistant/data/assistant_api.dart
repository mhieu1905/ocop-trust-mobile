import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'assistant_models.dart';

/// AI Product Advisor API wired to `/chatbot/sessions` and `/chatbot/sessions/:id/messages`.
class AssistantApi {
  AssistantApi(this._apiClient);

  final ApiClient _apiClient;

  Future<ChatbotSessionInfo> createSession({String? title}) async {
    final response = await _apiClient.post<ChatbotSessionInfo>(
      '/chatbot/sessions',
      data: <String, dynamic>{
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
      },
      parser: (raw) => ChatbotSessionInfo.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ChatbotReplyModel> sendMessage({
    required String sessionId,
    required String content,
    String? guestToken,
  }) async {
    final response = await _apiClient.post<ChatbotReplyModel>(
      '/chatbot/sessions/$sessionId/messages',
      data: <String, dynamic>{'content': content.trim()},
      headers: (guestToken != null && guestToken.isNotEmpty)
          ? <String, dynamic>{'X-Chatbot-Guest-Token': guestToken}
          : null,
      parser: (raw) => ChatbotReplyModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<List<ChatbotSessionInfo>> listSessions({
    int page = 1,
    int limit = 20,
  }) async {
    final response = await _apiClient.get<List<ChatbotSessionInfo>>(
      '/chatbot/sessions',
      queryParameters: <String, dynamic>{'page': page, 'limit': limit},
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(ChatbotSessionInfo.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ChatbotSessionInfo.fromJson)
              .toList();
        }
        return const <ChatbotSessionInfo>[];
      },
    );
    return response.data;
  }

  Future<List<AssistantChatMessage>> getSessionMessages(
    String sessionId, {
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get<List<AssistantChatMessage>>(
      '/chatbot/sessions/$sessionId/messages',
      queryParameters: <String, dynamic>{'page': page, 'limit': limit},
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(AssistantChatMessage.fromHistoryJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssistantChatMessage.fromHistoryJson)
              .toList();
        }
        return const <AssistantChatMessage>[];
      },
    );
    return response.data;
  }

  Future<void> deleteSession(String sessionId) async {
    await _apiClient.delete<Object?>(
      '/chatbot/sessions/$sessionId',
      parser: (raw) => raw,
    );
  }
}

final assistantApiProvider = Provider<AssistantApi>((ref) {
  return AssistantApi(ref.watch(apiClientProvider));
});

final assistantSessionsProvider =
    FutureProvider<List<ChatbotSessionInfo>>((ref) async {
  return ref.watch(assistantApiProvider).listSessions();
});
