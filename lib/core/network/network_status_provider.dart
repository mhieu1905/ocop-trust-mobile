import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/env.dart';

/// Connectivity state surfaced across the app shell.
enum NetworkConnectionState {
  online,
  offline,
  reconnected,
}

typedef ConnectivityProbe = Future<bool> Function();

/// Default DNS reachability probe targeting the configured API host.
Future<bool> defaultConnectivityProbe() async {
  final uri = Uri.tryParse(Env.apiBaseUrl);
  final host = (uri != null && uri.host.isNotEmpty)
      ? uri.host
      : 'api.ocop-trust.online';
  try {
    final addresses =
        await InternetAddress.lookup(host).timeout(const Duration(seconds: 4));
    return addresses.isNotEmpty && addresses.first.rawAddress.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Injectable probe provider for deterministic unit testing.
final connectivityProbeProvider = Provider<ConnectivityProbe>(
  (ref) => defaultConnectivityProbe,
);

/// Tracks live connectivity state with zero idle polling:
/// enters `offline` immediately on network errors and auto-probes every 6s
/// until connectivity recovers.
class NetworkStatusNotifier extends Notifier<NetworkConnectionState> {
  Timer? _retryTimer;
  Timer? _reconnectedClearTimer;
  bool _isChecking = false;

  @override
  NetworkConnectionState build() {
    ref.onDispose(_cancelTimers);
    return NetworkConnectionState.online;
  }

  void reportNetworkFailure() {
    if (state == NetworkConnectionState.offline) {
      return;
    }
    _reconnectedClearTimer?.cancel();
    state = NetworkConnectionState.offline;
    _startAutoRecoveryPolling();
  }

  void reportNetworkSuccess() {
    if (state == NetworkConnectionState.offline) {
      _transitionToReconnected();
    }
  }

  Future<bool> checkNow() async {
    if (_isChecking) {
      return state != NetworkConnectionState.offline;
    }
    _isChecking = true;
    try {
      final probe = ref.read(connectivityProbeProvider);
      final reachable = await probe();
      if (reachable) {
        if (state == NetworkConnectionState.offline) {
          _transitionToReconnected();
        } else {
          state = NetworkConnectionState.online;
        }
      } else {
        reportNetworkFailure();
      }
      return reachable;
    } finally {
      _isChecking = false;
    }
  }

  void _startAutoRecoveryPolling() {
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      unawaited(checkNow());
    });
  }

  void _transitionToReconnected() {
    _retryTimer?.cancel();
    _retryTimer = null;
    state = NetworkConnectionState.reconnected;
    _reconnectedClearTimer?.cancel();
    _reconnectedClearTimer = Timer(const Duration(seconds: 3), () {
      if (state == NetworkConnectionState.reconnected) {
        state = NetworkConnectionState.online;
      }
    });
  }

  void _cancelTimers() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _reconnectedClearTimer?.cancel();
    _reconnectedClearTimer = null;
  }
}

final networkStatusProvider =
    NotifierProvider<NetworkStatusNotifier, NetworkConnectionState>(
  NetworkStatusNotifier.new,
);
