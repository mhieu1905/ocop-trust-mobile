import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'assistant_models.dart';

/// AI Product Advisor API wired to `/chatbot/sessions` and `/chatbot/sessions/:id/messages`.
class AssistantApi {
  AssistantApi(this._apiClient);

  final ApiClient _apiClient;

  Future<String> createSession({String? title}) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/chatbot/sessions',
      data: <String, dynamic>{
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
      },
      parser: (raw) => (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
    );
    return response.data['id']?.toString() ?? '';
  }

  Future<ChatbotReplyModel> sendMessage({
    required String sessionId,
    required String content,
  }) async {
    final response = await _apiClient.post<ChatbotReplyModel>(
      '/chatbot/sessions/$sessionId/messages',
      data: <String, dynamic>{'content': content.trim()},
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
