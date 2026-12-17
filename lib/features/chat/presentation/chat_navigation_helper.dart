import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/chat_api.dart';
import '../data/chat_models.dart';

/// Opens or starts a 1-on-1 conversation with [shopId] and navigates to `/chats/:id`.
Future<void> openShopChat({
  required BuildContext context,
  required WidgetRef ref,
  required String shopId,
  String? shopName,
  String? shopLogoUrl,
  String? contextProductId,
  String? contextProductName,
  String? contextOrderId,
  String? contextOrderNo,
}) async {
  final auth = ref.read(authControllerProvider);
  if (!auth.isAuthenticated) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Vui lòng đăng nhập để nhắn tin với Hợp tác xã.'),
      ),
    );
    await context.push('/login');
    return;
  }

  try {
    final conv = await ref
        .read(chatApiProvider)
        .startOrGetConversation(shopId: shopId);
    if (!context.mounted) {
      return;
    }
    await context.push(
      '/chats/${conv.id}',
      extra: ChatRoomRouteArgs(
        shopName: shopName ?? conv.displayShopName,
        shopLogoUrl: shopLogoUrl ?? conv.shopLogoUrl,
        contextProductId: contextProductId,
        contextProductName: contextProductName,
        contextOrderId: contextOrderId,
        contextOrderNo: contextOrderNo,
      ),
    );
  } on ApiException catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể mở cuộc trò chuyện lúc này.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    }
  }
}
