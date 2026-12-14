import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/presentation/auth_controller.dart';
import 'notification_models.dart';

/// Notifications REST API wired to `/me/notifications/*`.
class NotificationApi {
  NotificationApi(this._apiClient);

  final ApiClient _apiClient;

  Future<List<NotificationModel>> getNotifications({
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
    return response.data;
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

/// Lightweight foreground SSE listener on `GET /notifications/stream`
/// that keeps the unread badge count updated in real time.
class UnreadNotificationCountNotifier extends AsyncNotifier<int> {
  CancelToken? _sseCancelToken;
  StreamSubscription<String>? _sseSubscription;

  @override
  Future<int> build() async {
    ref.onDispose(_closeSse);

    final authState = ref.watch(authControllerProvider);
    if (!authState.isAuthenticated) {
      _closeSse();
      return 0;
    }

    final count = await ref.watch(notificationApiProvider).getUnreadCount();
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

  Future<void> _connectSse() async {
    _closeSse();
    final token = await ref.read(tokenStorageProvider).getAccessToken();
    if (token == null || token.isEmpty) {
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
      if (stream == null) {
        return;
      }

      _sseSubscription = stream
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (line.startsWith('data:')) {
            final current = state.valueOrNull ?? 0;
            state = AsyncValue.data(current + 1);
          }
        },
        onError: (_) {
          // Silently ignore transient SSE disconnects; REST refresh remains authoritative.
        },
      );
    } catch (_) {
      // Ignore SSE startup failure when offline or backend stream is unavailable.
    }
  }

  void _closeSse() {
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
final notificationsListProvider =
    FutureProvider.family<List<NotificationModel>, bool>(
  (ref, unreadOnly) async {
    final authState = ref.watch(authControllerProvider);
    if (!authState.isAuthenticated) {
      return const <NotificationModel>[];
    }
    return ref
        .watch(notificationApiProvider)
        .getNotifications(unreadOnly: unreadOnly);
  },
);
