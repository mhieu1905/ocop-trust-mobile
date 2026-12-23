import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_page.dart';
import '../../../core/network/network_status_provider.dart';
import '../../../core/network/paginated_list_controller.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../chat/data/chat_api.dart';
import 'notification_models.dart';

/// Notifications REST API wired to `/me/notifications/*`.
class NotificationApi {
  NotificationApi(this._apiClient);

  final ApiClient _apiClient;

  Future<ApiPage<NotificationModel>> getNotifications({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
  }) async {
    final response = await _apiClient.get<List<NotificationModel>>(
      '/me/notifications',
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
        if (unreadOnly) 'unreadOnly': true,
      },
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(NotificationModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(NotificationModel.fromJson)
              .toList();
        }
        return const <NotificationModel>[];
      },
    );
    return apiPageFromEnvelope(response, page: page, limit: limit);
  }

  Future<int> getUnreadCount() async {
    final response = await _apiClient.get<int>(
      '/me/notifications/unread-count',
      parser: (raw) {
        if (raw is Map<String, dynamic>) {
          return (raw['unreadCount'] as num?)?.toInt() ??
              (raw['count'] as num?)?.toInt() ??
              0;
        }
        if (raw is num) {
          return raw.toInt();
        }
        return 0;
      },
    );
    return response.data;
  }

  Future<void> markAsRead(String id) async {
    await _apiClient.patch<Object?>(
      '/me/notifications/$id/read',
      parser: (raw) => raw,
    );
  }

  Future<void> markAllAsRead() async {
    await _apiClient.patch<Object?>(
      '/me/notifications/read-all',
      parser: (raw) => raw,
    );
  }
}

final notificationApiProvider = Provider<NotificationApi>((ref) {
  return NotificationApi(ref.watch(apiClientProvider));
});

/// Latest real-time notification received over SSE to surface as an in-app banner.
final incomingNotificationProvider =
    StateProvider<NotificationModel?>((ref) => null);

/// Foreground SSE listener on `GET /notifications/stream` that keeps the unread
/// badge count updated, emits live notification banners, and auto-reconnects.
class UnreadNotificationCountNotifier extends AsyncNotifier<int> {
  CancelToken? _sseCancelToken;
  StreamSubscription<String>? _sseSubscription;
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  bool _disposed = false;

  @override
  Future<int> build() async {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _closeSse();
    });

    ref.listen<NetworkConnectionState>(networkStatusProvider, (prev, next) {
      if (prev == NetworkConnectionState.offline &&
          next != NetworkConnectionState.offline &&
          ref.read(authControllerProvider).isAuthenticated) {
        _reconnectAttempt = 0;
        unawaited(_connectSse());
        unawaited(refresh());
      }
    });

    final authState = ref.watch(authControllerProvider);
    if (!authState.isAuthenticated) {
      _closeSse();
      return 0;
    }

    final count = await ref.watch(notificationApiProvider).getUnreadCount();
    _reconnectAttempt = 0;
    unawaited(_connectSse());
    return count;
  }

  Future<void> refresh() async {
    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated) {
      state = const AsyncValue.data(0);
      return;
    }
    state = await AsyncValue.guard(
      () => ref.read(notificationApiProvider).getUnreadCount(),
    );
  }

  /// Parses an SSE `data:` line into a [NotificationModel] when valid JSON.
  static NotificationModel? parseSsePayload(String rawDataLine) {
    final payloadText = rawDataLine.replaceFirst(RegExp(r'^data:\s*'), '').trim();
    if (payloadText.isEmpty || payloadText == '[DONE]') {
      return null;
    }
    try {
      final decoded = jsonDecode(payloadText);
      if (decoded is Map<String, dynamic>) {
        final inner = decoded['data'] is Map<String, dynamic>
            ? decoded['data'] as Map<String, dynamic>
            : decoded;
        final title = inner['title']?.toString() ?? '';
        final body = inner['body']?.toString() ?? '';
        if (title.isEmpty && body.isEmpty) {
          return null;
        }
        return NotificationModel.fromJson(inner);
      }
    } catch (_) {
      // Ignore heartbeat / non-JSON SSE frames.
    }
    return null;
  }

  Future<void> _connectSse() async {
    if (_disposed || !ref.read(authControllerProvider).isAuthenticated) {
      return;
    }
    _closeSse();

    final token = await ref.read(tokenStorageProvider).getAccessToken();
    if (token == null || token.isEmpty || _disposed) {
      return;
    }

    final cancelToken = CancelToken();
    _sseCancelToken = cancelToken;

    final sseDio = Dio(
      BaseOptions(
        baseUrl: Env.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: Duration.zero,
        headers: <String, String>{
          'Accept': 'text/event-stream',
          'Authorization': 'Bearer $token',
        },
      ),
    );

    try {
      final response = await sseDio.get<ResponseBody>(
        '/notifications/stream',
        cancelToken: cancelToken,
        options: Options(responseType: ResponseType.stream),
      );
      final stream = response.data?.stream;
      if (stream == null || _disposed) {
        return;
      }

      _reconnectAttempt = 0;

      _sseSubscription = stream
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (!line.startsWith('data:')) {
            return;
          }
          final current = state.valueOrNull ?? 0;
          state = AsyncValue.data(current + 1);

          final parsed = parseSsePayload(line);
          if (parsed != null) {
            ref.read(incomingNotificationProvider.notifier).state = parsed;
            ref.invalidate(notificationsListProvider(false));
            ref.invalidate(notificationsListProvider(true));
            if (parsed.isNewMessage) {
              ref.invalidate(unreadChatCountProvider);
            }
          }
        },
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed || !ref.read(authControllerProvider).isAuthenticated) {
      return;
    }
    if (ref.read(networkStatusProvider) == NetworkConnectionState.offline) {
      return;
    }
    _reconnectTimer?.cancel();
    final delaySeconds = (3 * (1 << _reconnectAttempt)).clamp(3, 30);
    _reconnectAttempt = (_reconnectAttempt + 1).clamp(0, 4);
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      unawaited(_connectSse());
    });
  }

  void _closeSse() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _sseSubscription?.cancel();
    _sseSubscription = null;
    _sseCancelToken?.cancel();
    _sseCancelToken = null;
  }
}

final unreadNotificationCountProvider =
    AsyncNotifierProvider<UnreadNotificationCountNotifier, int>(
  UnreadNotificationCountNotifier.new,
);

/// Fetches paginated notification inbox filtered by `unreadOnly`.
final notificationsListProvider = AsyncNotifierProvider.autoDispose.family<
    PaginatedListController<NotificationModel, bool>,
    PaginatedList<NotificationModel>,
    bool>(
  () => PaginatedListController(
    (ref, unreadOnly) {
      final userId =
          ref.watch(authControllerProvider.select((auth) => auth.user?.id));
      if (userId == null) return null;
      final api = ref.watch(notificationApiProvider);
      return (page) => api.getNotifications(page: page, unreadOnly: unreadOnly);
    },
    (notification) => notification.id,
  ),
);
