/// Session metadata returned from `POST /chatbot/sessions` and `GET /chatbot/sessions`.
class ChatbotSessionInfo {
  const ChatbotSessionInfo({
    required this.id,
    this.title,
    this.lastMessageAt,
    this.createdAt,
    this.guestToken,
  });

  final String id;
  final String? title;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;
  final String? guestToken;

  String get displayTitle =>
      (title != null && title!.trim().isNotEmpty)
          ? title!.trim()
          : 'Cuộc trò chuyện OCOP AI';

  factory ChatbotSessionInfo.fromJson(Map<String, dynamic> json) {
    final token = json['guestToken']?.toString();
    return ChatbotSessionInfo(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString(),
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.tryParse(json['lastMessageAt'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      guestToken: (token != null && token.isNotEmpty) ? token : null,
    );
  }
}

/// Recommended product card returned inside `ChatbotReplyResult`.
class ChatbotProductSuggestion {
  const ChatbotProductSuggestion({
    required this.id,
    required this.name,
    this.originProvince,
    this.ocopStar,
    this.minPrice,
  });

  final String id;
  final String name;
  final String? originProvince;
  final int? ocopStar;
  final num? minPrice;

  factory ChatbotProductSuggestion.fromJson(Map<String, dynamic> json) {
    return ChatbotProductSuggestion(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      originProvince: json['originProvince']?.toString(),
      ocopStar: (json['ocopStar'] as num?)?.toInt(),
      minPrice: (json['minPrice'] as num?) ??
          (json['price'] as num?) ??
          num.tryParse('${json['minPrice'] ?? json['price']}'),
    );
  }
}

/// Local chat bubble model for the AI Assistant screen.
class AssistantChatMessage {
  const AssistantChatMessage({
    required this.id,
    required this.isUser,
    required this.content,
    this.recommendedProducts = const <ChatbotProductSuggestion>[],
    this.suggestedFollowUps = const <String>[],
  });

  final String id;
  final bool isUser;
  final String content;
  final List<ChatbotProductSuggestion> recommendedProducts;
  final List<String> suggestedFollowUps;

  factory AssistantChatMessage.fromHistoryJson(Map<String, dynamic> json) {
    final role = (json['role']?.toString() ?? '').toUpperCase();
    final metadata = json['metadata'] is Map<String, dynamic>
        ? json['metadata'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawFollowUps = metadata['suggestedFollowUps'];
    return AssistantChatMessage(
      id: json['id']?.toString() ?? '',
      isUser: role == 'USER',
      content: json['content']?.toString() ?? '',
      suggestedFollowUps: rawFollowUps is List
          ? rawFollowUps
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList()
          : const <String>[],
    );
  }
}

/// Response from `POST /chatbot/sessions/:id/messages`.
class ChatbotReplyModel {
  const ChatbotReplyModel({
    required this.sessionId,
    required this.messageId,
    required this.reply,
    this.recommendedProducts = const <ChatbotProductSuggestion>[],
    this.suggestedFollowUps = const <String>[],
  });

  final String sessionId;
  final String messageId;
  final String reply;
  final List<ChatbotProductSuggestion> recommendedProducts;
  final List<String> suggestedFollowUps;

  factory ChatbotReplyModel.fromJson(Map<String, dynamic> json) {
    final rawProducts = json['recommendedProducts'];
    final rawFollowUps = json['suggestedFollowUps'];
    return ChatbotReplyModel(
      sessionId: json['sessionId']?.toString() ?? '',
      messageId: json['messageId']?.toString() ?? '',
      reply: json['reply']?.toString() ?? '',
      recommendedProducts: rawProducts is List
          ? rawProducts
              .whereType<Map<String, dynamic>>()
              .map(ChatbotProductSuggestion.fromJson)
              .toList()
          : const <ChatbotProductSuggestion>[],
      suggestedFollowUps: rawFollowUps is List
          ? rawFollowUps.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const <String>[],
    );
  }
}
