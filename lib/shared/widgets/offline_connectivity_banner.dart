import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_colors.dart';
import '../../core/network/network_status_provider.dart';

/// Persistent top banner displayed whenever device connectivity drops,
/// with a manual retry button and automatic recovery confirmation.
class OfflineConnectivityBanner extends ConsumerStatefulWidget {
  const OfflineConnectivityBanner({super.key});

  @override
  ConsumerState<OfflineConnectivityBanner> createState() =>
      _OfflineConnectivityBannerState();
}

class _OfflineConnectivityBannerState
    extends ConsumerState<OfflineConnectivityBanner> {
  bool _isRetrying = false;

  Future<void> _handleRetry() async {
    if (_isRetrying) {
      return;
    }
    setState(() => _isRetrying = true);
    try {
      await ref.read(networkStatusProvider.notifier).checkNow();
    } finally {
      if (mounted) {
        setState(() => _isRetrying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(networkStatusProvider);
    final isVisible = status != NetworkConnectionState.online;
    final isOffline = status == NetworkConnectionState.offline;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: !isVisible
          ? const SizedBox.shrink()
          : Material(
              key: ValueKey<NetworkConnectionState>(status),
              color: isOffline
                  ? const Color(0xFF991B1B)
                  : AppColors.brandPrimary,
              elevation: 4,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isOffline
                            ? Icons.wifi_off_rounded
                            : Icons.wifi_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isOffline
                              ? 'Không có kết nối mạng. Đang tự động kết nối lại...'
                              : 'Đã khôi phục kết nối mạng',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (isOffline)
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          onPressed: _isRetrying ? null : _handleRetry,
                          child: _isRetrying
                              ? const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Thử lại',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
