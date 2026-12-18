import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/notifications/data/notification_api.dart';
import '../shared/widgets/in_app_notification_banner.dart';
import '../shared/widgets/offline_connectivity_banner.dart';
import 'router.dart';
import 'theme/app_theme.dart';

/// Root widget for the OCOP-Trust Mobile application.
class OcopTrustApp extends ConsumerWidget {
  const OcopTrustApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    // Keep foreground SSE notification listener alive across all screens.
    ref.watch(unreadNotificationCountProvider);

    return MaterialApp.router(
      title: 'OCOP-Trust',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          children: [
            if (child != null) child,
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OfflineConnectivityBanner(),
                  InAppNotificationBanner(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
