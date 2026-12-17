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
  final _picker = ImagePicker();

  final List<ChatMessageModel> _messages = <ChatMessageModel>[];
  Timer? _pollTimer;
  bool _isLoading = true;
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
      final items = await api.getMessages(widget.conversationId, limit: 60);
      await api.markAsRead(widget.conversationId);
      ref.invalidate(unreadChatCountProvider);
      if (!mounted) {
        return;
      }
      final sorted = List<ChatMessageModel>.from(items)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      setState(() {
        _messages
          ..clear()
          ..addAll(sorted);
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
      final newer = await api.getMessages(
        widget.conversationId,
        after: afterIso,
        limit: 50,
      );
      if (!mounted || newer.isEmpty) {
        return;
      }
      final existingIds = _messages.map((m) => m.id).toSet();
      final additions =
          newer.where((m) => !existingIds.contains(m.id)).toList();
      if (additions.isEmpty) {
        return;
      }
      setState(() {
        _messages.addAll(additions);
        _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      });
      await api.markAsRead(widget.conversationId);
      ref.invalidate(unreadChatCountProvider);
      _scrollToBottom();
    } catch (_) {
      // Silent retry on next polling interval.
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
      final media = await ref.read(mediaUploadServiceProvider).uploadPickedImage(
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
        : 'Hợp tác xã OCOP';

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
                                'Gửi tin nhắn cho Hợp tác xã để hỏi về mùa vụ, quy cách đóng gói hoặc đơn hàng của bạn.',
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                            itemCount: _messages.length,
                            itemBuilder: (context, index) {
                              final msg = _messages[index];
                              final isMine = msg.senderId == currentUserId;
                              return _ChatBubble(
                                message: msg,
                                isMine: isMine,
                              );
                            },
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
                    visualDensity: VisualDensity.compact,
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
                        child: InkWell(
                          onTap: () =>
                              setState(() => _pendingImages.removeAt(index)),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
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
                          hintText: 'Nhập tin nhắn cho Hợp tác xã...',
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
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, required this.isMine});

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
              InkWell(
                onTap: () =>
                    context.push('/products/${message.contextProduct!.id}'),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.14)
                        : AppColors.surfaceCanvas,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OcopStarBadge(stars: message.contextProduct!.ocopStar),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          message.contextProduct!.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: fgColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
                    : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
