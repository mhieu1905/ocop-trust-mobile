import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/media/media_upload_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/ocop_star_badge.dart';
import '../../../shared/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../data/chat_api.dart';
import '../data/chat_models.dart';

/// 1-on-1 Buyer <-> Seller chat room with REST `?after=` polling,
/// CHAT image uploads, and Product/Order context cards (`/chats/:id`).
class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.conversationId,
    this.args,
  });

  final String conversationId;
  final ChatRoomRouteArgs? args;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final _historyCenterKey = UniqueKey();
  final _picker = ImagePicker();

  final List<ChatMessageModel> _messages = <ChatMessageModel>[];
  final List<ChatMessageModel> _olderMessages = <ChatMessageModel>[];
  Timer? _pollTimer;
  bool _isLoading = true;
  bool _isLoadingOlder = false;
  bool _hasOlderMessages = false;
  int _historyPage = 1;
  String? _historyError;
  String? _loadError;
  bool _isSending = false;
  bool _isUploadingImage = false;
  final List<UploadedMediaResult> _pendingImages = <UploadedMediaResult>[];

  String? _pendingContextProductId;
  String? _pendingContextProductName;
  String? _pendingContextOrderId;
  String? _pendingContextOrderNo;

  @override
  void initState() {
    super.initState();
    _pendingContextProductId = widget.args?.contextProductId;
    _pendingContextProductName = widget.args?.contextProductName;
    _pendingContextOrderId = widget.args?.contextOrderId;
    _pendingContextOrderNo = widget.args?.contextOrderNo;

    _loadInitialMessages();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _pollNewMessages(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _loadInitialMessages() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final api = ref.read(chatApiProvider);
      final result = await api.getMessages(
        widget.conversationId,
        page: 1,
        limit: 60,
      );
      await api.markAsRead(widget.conversationId);
      ref.invalidate(unreadChatCountProvider);
      if (!mounted) {
        return;
      }
      final sorted = List<ChatMessageModel>.from(result.items)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      setState(() {
        _messages
          ..clear()
          ..addAll(sorted);
        _olderMessages.clear();
        _historyPage = 1;
        _hasOlderMessages = result.hasNextPage;
        _historyError = null;
        _isLoading = false;
      });
      _scrollToBottom();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError = 'Không thể tải nội dung cuộc trò chuyện.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pollNewMessages() async {
    if (!mounted || _isLoading) {
      return;
    }
    try {
      final afterIso = _messages.isNotEmpty
          ? _messages.last.createdAt.toUtc().toIso8601String()
          : null;
      final api = ref.read(chatApiProvider);
      final result = await api.getMessages(
        widget.conversationId,
        after: afterIso,
        limit: 50,
      );
      final wasAtLatest = !_scrollController.hasClients ||
          _scrollController.position.maxScrollExtent -
                  _scrollController.position.pixels <=
              48;
      if (!mounted || result.items.isEmpty) {
        return;
      }
      final seen = <String>{
        ..._messages.map((message) => message.id),
        ..._olderMessages.map((message) => message.id),
      };
      final additions =
          result.items.where((message) => seen.add(message.id)).toList();
      if (additions.isEmpty) {
        return;
      }
      setState(() {
        _messages.addAll(additions);
        _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      });
      await api.markAsRead(widget.conversationId);
      ref.invalidate(unreadChatCountProvider);
      if (wasAtLatest) _scrollToBottom();
    } catch (_) {
      // Silent retry on next polling interval.
    }
  }

  Future<void> _loadOlderMessages() async {
    if (_isLoadingOlder || !_hasOlderMessages || _isLoading) return;
    setState(() {
      _isLoadingOlder = true;
      _historyError = null;
    });
    try {
      final nextPage = _historyPage + 1;
      final result = await ref.read(chatApiProvider).getMessages(
            widget.conversationId,
            page: nextPage,
            limit: 60,
          );
      if (!mounted) return;
      final seen = <String>{
        ..._messages.map((message) => message.id),
        ..._olderMessages.map((message) => message.id),
      };
      final older = result.items
          .where((message) => seen.add(message.id))
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      setState(() {
        _olderMessages.addAll(older);
        _historyPage = nextPage;
        _hasOlderMessages = result.hasNextPage;
        _isLoadingOlder = false;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _historyError = error.message.isNotEmpty
              ? error.message
              : 'Không thể tải tin nhắn cũ. Vui lòng thử lại.';
          _isLoadingOlder = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _historyError = 'Không thể tải tin nhắn cũ.';
          _isLoadingOlder = false;
        });
      }
    }
  }

  Future<void> _pickAndUploadImage() async {
    if (_isUploadingImage || _pendingImages.length >= 5) {
      return;
    }
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) {
      return;
    }
    setState(() => _isUploadingImage = true);
    try {
      final media =
          await ref.read(mediaUploadServiceProvider).uploadPickedImage(
                file: picked,
                purpose: MediaPurpose.chat,
              );
      if (mounted) {
        setState(() {
          _pendingImages.add(media);
          _isUploadingImage = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _isUploadingImage = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  Future<void> _send() async {
    final text = _inputController.text.trim();
    if (_isSending || (text.isEmpty && _pendingImages.isEmpty)) {
      return;
    }

    setState(() => _isSending = true);
    try {
      final sent = await ref.read(chatApiProvider).sendMessage(
            conversationId: widget.conversationId,
            content: text.isNotEmpty ? text : null,
            mediaIds: _pendingImages.map((m) => m.id).toList(),
            contextProductId: _pendingContextProductId,
            contextOrderId: _pendingContextOrderId,
          );
      if (!mounted) {
        return;
      }
      _inputController.clear();
      setState(() {
        if (!_messages.any((m) => m.id == sent.id)) {
          _messages.add(sent);
        }
        _pendingImages.clear();
        _pendingContextProductId = null;
        _pendingContextProductName = null;
        _pendingContextOrderId = null;
        _pendingContextOrderNo = null;
        _isSending = false;
      });
      _scrollToBottom();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _isSending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể gửi tin nhắn. Vui lòng thử lại.'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId =
        ref.watch(authControllerProvider.select((s) => s.user?.id)) ?? '';
    final shopName = widget.args?.shopName?.trim().isNotEmpty == true
        ? widget.args!.shopName!.trim()
        : 'Gian hàng OCOP';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: AppColors.brandPrimarySoft,
              backgroundImage: widget.args?.shopLogoUrl != null &&
                      widget.args!.shopLogoUrl!.isNotEmpty
                  ? CachedNetworkImageProvider(widget.args!.shopLogoUrl!)
                  : null,
              child: widget.args?.shopLogoUrl == null ||
                      widget.args!.shopLogoUrl!.isEmpty
                  ? const Icon(
                      Icons.storefront_rounded,
                      size: 18,
                      color: AppColors.brandPrimary,
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                shopName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const LoadingStateView(message: 'Đang tải tin nhắn...')
                : _loadError != null
                    ? ErrorStateView(
                        message: _loadError!,
                        onRetry: _loadInitialMessages,
                      )
                    : _messages.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.chat_outlined,
                            title: 'Bắt đầu cuộc trò chuyện',
                            subtitle:
                                'Gửi tin nhắn cho gian hàng để hỏi về mùa vụ, quy cách đóng gói hoặc đơn hàng của bạn.',
                          )
                        : Column(
                            children: [
                              if (_hasOlderMessages ||
                                  _isLoadingOlder ||
                                  _historyError != null)
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 8, 12, 0),
                                  child: _isLoadingOlder
                                      ? const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        )
                                      : TextButton(
                                          onPressed: _loadOlderMessages,
                                          child: Text(
                                            _historyError == null
                                                ? 'Tải tin nhắn cũ'
                                                : 'Thử lại tải tin nhắn cũ',
                                          ),
                                        ),
                                )
                              else
                                const SizedBox(height: 56),
                              Expanded(
                                child: _buildMessageScroll(currentUserId),
                              ),
                            ],
                          ),
          ),
          if (_pendingContextProductId != null ||
              _pendingContextOrderId != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: AppColors.brandPrimaryTint,
              child: Row(
                children: [
                  Icon(
                    _pendingContextProductId != null
                        ? Icons.eco_outlined
                        : Icons.receipt_long_outlined,
                    size: 18,
                    color: AppColors.brandPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _pendingContextProductId != null
                          ? 'Đính kèm SP: ${_pendingContextProductName ?? 'Sản phẩm OCOP'}'
                          : 'Đính kèm đơn: ${_pendingContextOrderNo ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandPrimaryDark,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Bỏ nội dung đính kèm',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    visualDensity: VisualDensity.standard,
                    onPressed: () => setState(() {
                      _pendingContextProductId = null;
                      _pendingContextProductName = null;
                      _pendingContextOrderId = null;
                      _pendingContextOrderNo = null;
                    }),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          if (_pendingImages.isNotEmpty)
            Container(
              height: 76,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: AppColors.surfaceCard,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _pendingImages.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final img = _pendingImages[index];
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CachedNetworkImage(
                          imageUrl: img.url,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: ChatImageRemoveButton(
                          onPressed: () =>
                              setState(() => _pendingImages.removeAt(index)),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.surfaceCard,
              border: Border(top: BorderSide(color: AppColors.borderSubtle)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Gửi ảnh',
                      onPressed: _isUploadingImage ? null : _pickAndUploadImage,
                      icon: _isUploadingImage
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              Icons.image_outlined,
                              color: AppColors.brandPrimary,
                            ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'Nhập tin nhắn…',
                          filled: true,
                          fillColor: AppColors.surfaceCanvas,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor: AppColors.brandPrimary,
                      child: IconButton(
                        tooltip:
                            _isSending ? 'Đang gửi tin nhắn' : 'Gửi tin nhắn',
                        onPressed: _isSending ? null : _send,
                        icon: _isSending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageScroll(String currentUserId) {
    final olderInDisplayOrder = _olderMessages.reversed.toList();
    return CustomScrollView(
      controller: _scrollController,
      center: _historyCenterKey,
      slivers: [
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final message = olderInDisplayOrder[index];
              return _buildBubble(message, currentUserId);
            },
            childCount: olderInDisplayOrder.length,
          ),
        ),
        SliverList(
          key: _historyCenterKey,
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildBubble(_messages[index], currentUserId),
            childCount: _messages.length,
          ),
        ),
      ],
    );
  }

  Widget _buildBubble(ChatMessageModel message, String currentUserId) {
    return _ChatBubble(
      key: ValueKey(message.id),
      message: message,
      isMine: message.senderId == currentUserId,
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({super.key, required this.message, required this.isMine});

  final ChatMessageModel message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final bgColor = isMine ? AppColors.brandPrimary : AppColors.surfaceCard;
    final fgColor = isMine ? Colors.white : AppColors.textPrimary;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMine ? 16 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 16),
          ),
          border: isMine ? null : Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.contextProduct != null) ...[
              _ChatProductContextCard(
                product: message.contextProduct!,
                isMine: isMine,
              ),
            ],
            if (message.contextOrder != null) ...[
              InkWell(
                onTap: () =>
                    context.push('/orders/${message.contextOrder!.id}'),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.14)
                        : AppColors.surfaceCanvas,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đơn hàng ${message.contextOrder!.orderNo}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppFormatters.formatVnd(
                          message.contextOrder!.totalAmount,
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: isMine
                              ? Colors.white.withValues(alpha: 0.9)
                              : AppColors.priceRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (message.imageUrls.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: message.imageUrls.map((url) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: url,
                      width: 150,
                      height: 150,
                      fit: BoxFit.cover,
                    ),
                  );
                }).toList(),
              ),
              if (message.content != null && message.content!.isNotEmpty)
                const SizedBox(height: 6),
            ],
            if (message.content != null && message.content!.isNotEmpty)
              Text(
                message.content!,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: fgColor,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              AppFormatters.formatDateTime(message.createdAt),
              style: TextStyle(
                fontSize: 10.5,
                color: isMine
                    ? Colors.white.withValues(alpha: 0.72)
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Removes a pending image with an accessible touch target.
class ChatImageRemoveButton extends StatelessWidget {
  const ChatImageRemoveButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Xóa ảnh đính kèm',
        onPressed: onPressed,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        visualDensity: VisualDensity.standard,
        padding: EdgeInsets.zero,
        alignment: Alignment.topRight,
        icon: Container(
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
              color: Colors.black54, shape: BoxShape.circle),
          child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
        ),
      );
}

/// Embedded product preview card inside a chat bubble showing thumbnail,
/// OCOP star badge, name, and VND price.
class _ChatProductContextCard extends ConsumerWidget {
  const _ChatProductContextCard({
    required this.product,
    required this.isMine,
  });

  final ChatContextProductModel product;
  final bool isMine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = (product.thumbnailUrl == null || product.price == null)
        ? ref.watch(productDetailProvider(product.id)).valueOrNull
        : null;
    final imageUrl = product.thumbnailUrl ?? detail?.displayImageUrl;
    final price = product.price ?? detail?.minPrice;

    final cardBg = isMine
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.surfaceCanvas;
    final fgColor = isMine ? Colors.white : AppColors.textPrimary;
    final priceColor = isMine ? AppColors.brandGoldSoft : AppColors.priceRed;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/products/${product.id}'),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 60,
                    height: 60,
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) =>
                                _ProductThumbFallback(isMine: isMine),
                          )
                        : _ProductThumbFallback(isMine: isMine),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OcopStarBadge(stars: product.ocopStar),
                      const SizedBox(height: 4),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                        ),
                      ),
                      if (price != null && price > 0) ...[
                        const SizedBox(height: 3),
                        Text(
                          AppFormatters.formatVnd(price),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: priceColor,
                          ),
                        ),
                      ],
                    ],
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

class _ProductThumbFallback extends StatelessWidget {
  const _ProductThumbFallback({required this.isMine});

  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: isMine
          ? Colors.white.withValues(alpha: 0.16)
          : AppColors.brandPrimarySoft,
      child: Center(
        child: Icon(
          Icons.eco_outlined,
          size: 24,
          color: isMine ? Colors.white : AppColors.brandPrimary,
        ),
      ),
    );
  }
}
