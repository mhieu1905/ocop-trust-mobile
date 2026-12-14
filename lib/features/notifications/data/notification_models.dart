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

  String? get orderId {
    final val = metadata['orderId']?.toString();
    return (val != null && val.isNotEmpty) ? val : null;
  }

  String? get batchHash {
    final val = metadata['batchHash']?.toString();
    return (val != null && val.isNotEmpty) ? val : null;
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
