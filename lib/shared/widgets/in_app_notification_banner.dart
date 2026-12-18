import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/router.dart';
import '../../app/theme/app_colors.dart';
import '../../features/notifications/data/notification_api.dart';
import '../../features/notifications/data/notification_models.dart';

/// Floating top notification banner triggered by live SSE events across the app.
/// Renders an urgent red style for `BATCH_RECALLED` alerts and navigates directly
/// to the notification's target screen on tap.
class InAppNotificationBanner extends ConsumerStatefulWidget {
  const InAppNotificationBanner({super.key});

  @override
  ConsumerState<InAppNotificationBanner> createState() =>
      _InAppNotificationBannerState();
}

class _InAppNotificationBannerState
    extends ConsumerState<InAppNotificationBanner> {
  Timer? _autoDismissTimer;
  NotificationModel? _activeNotification;

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    super.dispose();
  }

  void _showNotification(NotificationModel notification) {
    _autoDismissTimer?.cancel();
    setState(() => _activeNotification = notification);

    if (notification.isBatchRecallAlert) {
      unawaited(HapticFeedback.heavyImpact());
    } else {
      unawaited(HapticFeedback.lightImpact());
    }

    final duration = notification.isBatchRecallAlert
        ? const Duration(seconds: 9)
        : const Duration(seconds: 5);

    _autoDismissTimer = Timer(duration, () {
      if (mounted) {
        _dismiss();
      }
    });
  }

  void _dismiss() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    if (mounted) {
      setState(() => _activeNotification = null);
    }
    ref.read(incomingNotificationProvider.notifier).state = null;
  }

  void _handleTap(NotificationModel notification) {
    final targetRoute = notification.targetRoute;
    _dismiss();
    ref.read(appRouterProvider).push(targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<NotificationModel?>(incomingNotificationProvider, (_, next) {
      if (next != null) {
        _showNotification(next);
      }
    });

    final notification = _activeNotification;
    if (notification == null) {
      return const SizedBox.shrink();
    }

    final isUrgent = notification.isBatchRecallAlert;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Material(
          color: isUrgent ? const Color(0xFF991B1B) : AppColors.surfaceCard,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _handleTap(notification),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isUrgent
                      ? Colors.white.withValues(alpha: 0.25)
                      : AppColors.brandPrimary.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isUrgent
                          ? Colors.white.withValues(alpha: 0.18)
                          : AppColors.brandPrimarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isUrgent
                          ? Icons.warning_amber_rounded
                          : (notification.isNewMessage
                              ? Icons.chat_bubble_rounded
                              : Icons.notifications_active_rounded),
                      color: isUrgent ? Colors.white : AppColors.brandPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isUrgent)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 2),
                            child: Text(
                              'CẢNH BÁO THU HỒI KHẨN CẤP',
                              style: TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        Text(
                          notification.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isUrgent
                                ? Colors.white
                                : AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (notification.body.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            notification.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isUrgent
                                  ? Colors.white.withValues(alpha: 0.9)
                                  : AppColors.textSecondary,
                              fontSize: 12.5,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng thông báo',
                    visualDensity: VisualDensity.compact,
                    onPressed: _dismiss,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: isUrgent ? Colors.white70 : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
