import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/load_more_footer.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/chat_api.dart';
import '../data/chat_models.dart';

/// Buyer inbox screen listing 1-on-1 conversations with OCOP shops (`/chats`).
class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tin nhắn')),
        body: EmptyStateView(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'Đăng nhập để xem tin nhắn',
          subtitle:
              'Trao đổi trực tiếp với gian hàng OCOP về sản phẩm và đơn hàng của bạn.',
          actionLabel: 'Đăng nhập ngay',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final conversationsAsync = ref.watch(chatConversationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tin nhắn')),
      body: RefreshIndicator(
        color: AppColors.brandPrimary,
        onRefresh: () async {
          ref.invalidate(chatConversationsProvider);
          ref.invalidate(unreadChatCountProvider);
        },
        child: conversationsAsync.when(
          skipLoadingOnRefresh: false,
          loading: () => const CardListSkeleton(itemCount: 4),
          error: (error, _) => ErrorStateView(
            message: error is ApiException
                ? error.message
                : 'Không thể tải danh sách hội thoại.',
            onRetry: () => ref.invalidate(chatConversationsProvider),
          ),
          data: (page) {
            final conversations = page.items;
            if (conversations.isEmpty) {
              return EmptyStateView(
                icon: Icons.forum_outlined,
                title: 'Chưa có cuộc trò chuyện nào',
                subtitle:
                    'Chọn nút nhắn tin trên trang sản phẩm, gian hàng hoặc đơn hàng để trao đổi với người bán.',
                actionLabel: 'Khám phá nông sản',
                onAction: () => context.go('/catalog'),
              );
            }

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: conversations.length + (page.hasNextPage ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == conversations.length) {
                  return LoadMoreFooter(
                    isLoading: page.isLoadingMore,
                    hasError: page.loadMoreFailed,
                    onLoadMore:
                        ref.read(chatConversationsProvider.notifier).loadMore,
                  );
                }
                final conv = conversations[index];
                final time = conv.lastMessageAt ?? conv.createdAt;
                return SurfaceCard(
                  padding: const EdgeInsets.all(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      await context.push(
                        '/chats/${conv.id}',
                        extra: ChatRoomRouteArgs(
                          shopName: conv.displayShopName,
                          shopLogoUrl: conv.shopLogoUrl,
                        ),
                      );
                      ref.invalidate(chatConversationsProvider);
                      ref.invalidate(unreadChatCountProvider);
                    },
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 25,
                          backgroundColor: AppColors.brandPrimarySoft,
                          backgroundImage: conv.shopLogoUrl != null &&
                                  conv.shopLogoUrl!.isNotEmpty
                              ? CachedNetworkImageProvider(conv.shopLogoUrl!)
                              : null,
                          child: conv.shopLogoUrl == null ||
                                  conv.shopLogoUrl!.isEmpty
                              ? const Icon(
                                  Icons.storefront_rounded,
                                  color: AppColors.brandPrimary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      conv.displayShopName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppFormatters.formatDate(time),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      conv.lastMessagePreview?.isNotEmpty ==
                                              true
                                          ? conv.lastMessagePreview!
                                          : 'Bắt đầu trò chuyện với gian hàng...',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: conv.unreadCount > 0
                                            ? AppColors.textPrimary
                                            : AppColors.textSecondary,
                                        fontWeight: conv.unreadCount > 0
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                  if (conv.unreadCount > 0) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.statusDanger,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        conv.unreadCount > 99
                                            ? '99+'
                                            : '${conv.unreadCount}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
