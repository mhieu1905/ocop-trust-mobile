import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/navigation/deep_link_parser.dart';
import '../features/account/presentation/account_screen.dart';
import '../features/account/presentation/address_book_screen.dart';
import '../features/account/presentation/edit_profile_screen.dart';
import '../features/assistant/presentation/assistant_screen.dart';
import '../features/auth/presentation/change_password_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/verify_email_screen.dart';
import '../features/cart/presentation/cart_screen.dart';
import '../features/catalog/presentation/catalog_screen.dart';
import '../features/catalog/presentation/product_detail_screen.dart';
import '../features/chat/data/chat_models.dart';
import '../features/chat/presentation/chat_list_screen.dart';
import '../features/chat/presentation/chat_room_screen.dart';
import '../features/checkout/data/checkout_models.dart';
import '../features/checkout/presentation/checkout_screen.dart';
import '../features/checkout/presentation/payos_payment_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/ocop_map/presentation/ocop_map_screen.dart';
import '../features/orders/presentation/order_detail_screen.dart';
import '../features/orders/presentation/orders_screen.dart';
import '../features/orders/presentation/my_return_requests_screen.dart';
import '../features/reviews/presentation/my_reviews_screen.dart';
import '../features/seller/presentation/seller_channel_screen.dart';
import '../features/seller/presentation/seller_order_screen.dart';
import '../features/seller/data/seller_channel_api.dart';
import '../features/seller/presentation/seller_dashboard_cards.dart';
import '../features/seller/presentation/seller_operations_screen.dart';
import '../features/seller/presentation/seller_product_screen.dart';
import '../features/seller_onboarding/presentation/seller_onboarding_screen.dart';
import '../features/shop/presentation/favorites_screen.dart';
import '../features/shop/presentation/shop_storefront_screen.dart';
import '../features/traceability/presentation/batch_traceability_result_screen.dart';
import '../features/traceability/presentation/qr_scanner_screen.dart';
import '../features/traceability/presentation/traceability_result_screen.dart';
import '../features/vouchers/presentation/voucher_hub_screen.dart';
import '../shared/widgets/app_shell.dart';

/// Application GoRouter configuration with a 5-tab persistent Consumer shell
/// and Deep Linking support for OCOP-Trust web & `ocoptrust://` URIs.
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    redirect: (context, state) {
      return DeepLinkParser.resolveRedirectPath(state.uri);
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Không tìm thấy trang')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link_off_rounded, size: 48),
              const SizedBox(height: 12),
              const Text(
                'Liên kết không tồn tại hoặc đã hết hiệu lực.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go('/'),
                child: const Text('Về Trang chủ OCOP-Trust'),
              ),
            ],
          ),
        ),
      ),
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomeScreen(),
                routes: _fullScreenRoutes(rootNavigatorKey),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/catalog',
                builder: (context, state) => const CatalogScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/scan',
                builder: (context, state) => const QrScannerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cart',
                builder: (context, state) => const CartScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/account',
                builder: (context, state) => const AccountScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

// Full-screen locations keep the home shell underneath when opened directly.
// Imperative pushes still render above the caller on the root navigator.
List<RouteBase> _fullScreenRoutes(GlobalKey<NavigatorState> rootNavigatorKey) =>
    [
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'verify-email',
        builder: (context, state) {
          final email = state.uri.queryParameters['email'] ?? '';
          return VerifyEmailScreen(email: email);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'security/password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'products/:id',
        builder: (context, state) {
          final productId = state.pathParameters['id'] ?? '';
          return ProductDetailScreen(productId: productId);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'shops/:id',
        builder: (context, state) {
          final shopId = state.pathParameters['id'] ?? '';
          return ShopStorefrontScreen(shopId: shopId);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'favorites',
        builder: (context, state) {
          final tab = state.uri.queryParameters['tab'];
          return FavoritesScreen(
            initialTabIndex: tab == 'shops' ? 1 : 0,
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'traceability/verify/:hash',
        redirect: (context, state) {
          final hash = state.pathParameters['hash'] ?? '';
          return '/traceability/${hash.toLowerCase()}';
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'traceability/batch/:hash',
        builder: (context, state) {
          final hash = state.pathParameters['hash'] ?? '';
          return BatchTraceabilityResultScreen(hash: hash);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'traceability/:hash',
        builder: (context, state) {
          final hash = state.pathParameters['hash'] ?? '';
          return TraceabilityResultScreen(hash: hash);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'checkout',
        builder: (context, state) {
          final args = state.extra is CheckoutRouteArgs
              ? state.extra as CheckoutRouteArgs
              : null;
          return CheckoutScreen(cartItemIds: args?.cartItemIds);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'checkout/payos',
        builder: (context, state) {
          final result = state.extra;
          if (result is! CheckoutResponseModel || result.orders.isEmpty) {
            return const OrdersScreen();
          }
          return PayOsPaymentScreen(checkoutResult: result);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'return-requests',
        builder: (context, state) => const MyReturnRequestsScreen(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) => MyReturnRequestDetailScreen(
              requestId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'orders',
        builder: (context, state) => const OrdersScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'orders/:id',
        builder: (context, state) {
          final orderId = state.pathParameters['id'] ?? '';
          return OrderDetailScreen(
            orderId: orderId,
            requestReturnOnOpen:
                state.uri.queryParameters['requestReturn'] == 'true',
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'assistant',
        builder: (context, state) => const AssistantScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'addresses',
        builder: (context, state) => const AddressBookScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'profile/edit',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'reviews',
        builder: (context, state) {
          final tab = state.uri.queryParameters['tab'];
          return MyReviewsScreen(initialTabIndex: tab == 'mine' ? 1 : 0);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'chats',
        builder: (context, state) => const ChatListScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'chats/:id',
        builder: (context, state) {
          final conversationId = state.pathParameters['id'] ?? '';
          final args = state.extra is ChatRoomRouteArgs
              ? state.extra as ChatRoomRouteArgs
              : null;
          return ChatRoomScreen(conversationId: conversationId, args: args);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'ocop-map',
        builder: (context, state) => const OcopMapScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'vouchers',
        builder: (context, state) => const VoucherHubScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'seller/onboarding',
        builder: (context, state) => const SellerOnboardingScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: 'seller',
        builder: (context, state) =>
            const SellerAccess(child: SellerChannelScreen()),
        routes: [
          GoRoute(
            parentNavigatorKey: rootNavigatorKey,
            path: 'shop',
            builder: (context, state) =>
                const SellerAccess(child: SellerShopEditorScreen()),
          ),
          GoRoute(
            parentNavigatorKey: rootNavigatorKey,
            path: 'inventory',
            builder: (context, state) =>
                const SellerAccess(child: SellerInventoryScreen()),
          ),
          for (final kind in SellerOperation.values)
            GoRoute(
              parentNavigatorKey: rootNavigatorKey,
              path: kind.path.split('/').last,
              builder: (context, state) => SellerAccess(
                child: SellerOperationsScreen(
                  kind: kind,
                  unreplied:
                      state.uri.queryParameters['unrepliedOnly'] == 'true',
                  initialStatus: kind == SellerOperation.returns &&
                          state.uri.queryParameters['status'] == 'PENDING'
                      ? 'PENDING'
                      : null,
                ),
              ),
              routes: [
                if (kind != SellerOperation.reviews)
                  GoRoute(
                    parentNavigatorKey: rootNavigatorKey,
                    path: ':id',
                    builder: (context, state) => SellerAccess(
                      child: SellerOperationDetailScreen(
                        kind: kind,
                        id: state.pathParameters['id']!,
                      ),
                    ),
                  ),
              ],
            ),
          GoRoute(
            parentNavigatorKey: rootNavigatorKey,
            path: 'products/new',
            builder: (context, state) =>
                const SellerAccess(child: SellerProductEditor()),
          ),
          GoRoute(
            parentNavigatorKey: rootNavigatorKey,
            path: 'products/:id',
            builder: (context, state) => SellerAccess(
              child: SellerProductScreen(id: state.pathParameters['id']!),
            ),
            routes: [
              GoRoute(
                parentNavigatorKey: rootNavigatorKey,
                path: 'edit',
                builder: (context, state) => SellerAccess(
                  child: SellerProductScreen(
                    id: state.pathParameters['id']!,
                    edit: true,
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            parentNavigatorKey: rootNavigatorKey,
            path: 'orders/:id',
            builder: (context, state) => SellerAccess(
              child: SellerOrderScreen(id: state.pathParameters['id']!),
            ),
          ),
        ],
      ),
    ];
