/// In-app notification matching `Notification` entity from `/me/notifications`.
class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.metadata = const <String, dynamic>{},
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final DateTime createdAt;
  final Map<String, dynamic> metadata;

  /// True when the notification is an urgent Blockchain batch recall alert.
  bool get isBatchRecallAlert =>
      metadata['eventType']?.toString() == 'BATCH_RECALLED';

  /// True when the notification represents a new Buyer-Seller chat message.
  bool get isNewMessage => type.toUpperCase() == 'NEW_MESSAGE';

  String? get orderId {
    final val = metadata['orderId']?.toString();
    return (val != null && val.isNotEmpty) ? val : null;
  }

  String? get batchHash {
    final val = metadata['batchHash']?.toString();
    return (val != null && val.isNotEmpty) ? val : null;
  }

  String? get conversationId {
    final val = metadata['conversationId']?.toString();
    return (val != null && val.isNotEmpty) ? val : null;
  }

  /// Resolves the best in-app route when a user taps this notification banner.
  String get targetRoute {
    if (isBatchRecallAlert && batchHash != null) {
      return '/traceability/batch/$batchHash';
    }
    if (isNewMessage) {
      return conversationId != null ? '/chats/$conversationId' : '/chats';
    }
    if (orderId != null) {
      return '/orders/$orderId';
    }
    return '/notifications';
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'];
    return NotificationModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? 'SYSTEM',
      isRead: json['isRead'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      metadata: rawMeta is Map<String, dynamic>
          ? rawMeta
          : const <String, dynamic>{},
    );
  }
}
