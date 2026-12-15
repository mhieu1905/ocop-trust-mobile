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
}

final assistantApiProvider = Provider<AssistantApi>((ref) {
  return AssistantApi(ref.watch(apiClientProvider));
});
