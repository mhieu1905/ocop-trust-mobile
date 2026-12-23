import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/ocop_star_badge.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/assistant_api.dart';
import '../data/assistant_models.dart';

/// Interactive AI OCOP Product Advisor screen wired to `/chatbot/sessions/*`.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  static const List<String> _starterPrompts = <String>[
    'Gợi ý đặc sản OCOP 5 sao làm quà biếu',
    'Tìm trà Thái Nguyên dưới 300.000đ',
    'Có mã giảm giá nào đang áp dụng không?',
  ];

  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  String? _sessionId;
  String? _guestToken;
  bool _isSending = false;
  final List<AssistantChatMessage> _messages = <AssistantChatMessage>[
    const AssistantChatMessage(
      id: 'welcome',
      isUser: false,
      content:
          'Xin chào! Mình là Trợ lý AI OCOP-Trust. Bạn cần tìm nông sản đặc sản vùng miền, quà biếu OCOP 3★–5★ hay kiểm tra ưu đãi nào hôm nay?',
      suggestedFollowUps: _starterPrompts,
    ),
  ];

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    _inputController.clear();
    setState(() {
      _isSending = true;
      _messages.add(
        AssistantChatMessage(
          id: 'user_${DateTime.now().millisecondsSinceEpoch}',
          isUser: true,
          content: text,
        ),
      );
    });
    _scrollToBottom();

    try {
      final api = ref.read(assistantApiProvider);
      if (_sessionId == null || _sessionId!.isEmpty) {
        final session = await api.createSession(
          title: text.length > 60 ? text.substring(0, 60) : text,
        );
        _sessionId = session.id;
        _guestToken = session.guestToken;
      }

      final reply = await api.sendMessage(
        sessionId: _sessionId!,
        content: text,
        guestToken: _guestToken,
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _messages.add(
          AssistantChatMessage(
            id: reply.messageId.isNotEmpty
                ? reply.messageId
                : 'ai_${DateTime.now().millisecondsSinceEpoch}',
            isUser: false,
            content: reply.reply,
            recommendedProducts: reply.recommendedProducts,
            suggestedFollowUps: reply.suggestedFollowUps,
          ),
        );
      });
      _scrollToBottom();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _messages.add(
          AssistantChatMessage(
            id: 'err_${DateTime.now().millisecondsSinceEpoch}',
            isUser: false,
            content: 'Xin lỗi, đã xảy ra lỗi: ${error.message}',
          ),
        );
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _messages.add(
          AssistantChatMessage(
            id: 'err_${DateTime.now().millisecondsSinceEpoch}',
            isUser: false,
            content: 'Không thể kết nối Trợ lý AI lúc này. Vui lòng thử lại.',
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _loadSessionHistory(ChatbotSessionInfo session) async {
    setState(() => _isSending = true);
    try {
      final history =
          await ref.read(assistantApiProvider).getSessionMessages(session.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _sessionId = session.id;
        _guestToken = null;
        _messages
          ..clear()
          ..addAll(
            history.isEmpty
                ? const <AssistantChatMessage>[
                    AssistantChatMessage(
                      id: 'empty-session',
                      isUser: false,
                      content:
                          'Cuộc trò chuyện này chưa có tin nhắn. Bạn muốn hỏi gì tiếp theo?',
                      suggestedFollowUps: _starterPrompts,
                    ),
                  ]
                : history,
          );
      });
      _scrollToBottom();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _openHistorySheet() async {
    ref.invalidate(assistantSessionsProvider);
    final selected = await showModalBottomSheet<ChatbotSessionInfo>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final sessionsAsync = sheetRef.watch(assistantSessionsProvider);
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.62,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 6, 12, 10),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Lịch sử tư vấn AI',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Đóng lịch sử tư vấn',
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: sessionsAsync.when(
                        loading: () => const LoadingStateView(
                          message: 'Đang tải lịch sử hội thoại...',
                        ),
                        error: (error, _) => ErrorStateView(
                          message: error is ApiException
                              ? error.message
                              : 'Không thể tải lịch sử hội thoại.',
                          onRetry: () =>
                              sheetRef.invalidate(assistantSessionsProvider),
                        ),
                        data: (sessions) {
                          if (sessions.isEmpty) {
                            return const EmptyStateView(
                              icon: Icons.history_rounded,
                              title: 'Chưa có lịch sử trò chuyện',
                              subtitle:
                                  'Các cuộc trò chuyện tư vấn nông sản OCOP của bạn sẽ được lưu tự động tại đây.',
                            );
                          }
                          return ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: sessions.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = sessions[index];
                              final isActive = item.id == _sessionId;
                              final timestamp =
                                  item.lastMessageAt ?? item.createdAt;
                              return SurfaceCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                color: isActive
                                    ? AppColors.brandPrimaryTint
                                    : AppColors.surfaceCard,
                                borderColor: isActive
                                    ? AppColors.brandPrimary
                                    : AppColors.borderSubtle,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => Navigator.of(sheetContext)
                                            .pop(item),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.displayTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            if (timestamp != null) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                AppFormatters.formatDateTime(
                                                  timestamp,
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Xóa hội thoại',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () async {
                                        try {
                                          await sheetRef
                                              .read(assistantApiProvider)
                                              .deleteSession(item.id);
                                          if (_sessionId == item.id &&
                                              mounted) {
                                            setState(() => _sessionId = null);
                                          }
                                          sheetRef.invalidate(
                                            assistantSessionsProvider,
                                          );
                                        } on ApiException catch (err) {
                                          if (sheetContext.mounted) {
                                            ScaffoldMessenger.of(sheetContext)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(err.message),
                                                backgroundColor:
                                                    AppColors.statusDanger,
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 20,
                                        color: AppColors.statusDanger,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (selected != null && mounted) {
      await _loadSessionHistory(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = ref.watch(
      authControllerProvider.select((s) => s.isAuthenticated),
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight:
            56 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppColors.brandPrimary,
                    AppColors.brandPrimaryDeep,
                  ],
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Trợ lý AI OCOP',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'Tư vấn đặc sản & quà biếu chuẩn gốc',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isAuthenticated)
            IconButton(
              tooltip: 'Lịch sử trò chuyện',
              onPressed: _isSending ? null : _openHistorySheet,
              icon: const Icon(Icons.history_rounded),
            ),
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            onPressed: _isSending
                ? null
                : () {
                    setState(() {
                      _sessionId = null;
                      _messages
                        ..clear()
                        ..add(
                          const AssistantChatMessage(
                            id: 'welcome',
                            isUser: false,
                            content:
                                'Đã bắt đầu cuộc trò chuyện mới. Bạn muốn mình tư vấn nông sản OCOP nào?',
                            suggestedFollowUps: _starterPrompts,
                          ),
                        );
                    });
                  },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              itemCount: _messages.length + (_isSending ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.brandPrimary,
                            ),
                          ),
                          SizedBox(width: 9),
                          Text(
                            'Trợ lý AI đang tìm nông sản phù hợp...',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final message = _messages[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: message.isUser
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: message.isUser
                            ? MainAxisAlignment.end
                            : MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (!message.isUser) ...[
                            Container(
                              width: 28,
                              height: 28,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: const BoxDecoration(
                                color: AppColors.brandPrimarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                size: 15,
                                color: AppColors.brandPrimary,
                              ),
                            ),
                          ],
                          Flexible(
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.78,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: message.isUser
                                    ? AppColors.brandPrimary
                                    : AppColors.surfaceCard,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(18),
                                  topRight: const Radius.circular(18),
                                  bottomLeft: Radius.circular(
                                    message.isUser ? 18 : 4,
                                  ),
                                  bottomRight: Radius.circular(
                                    message.isUser ? 4 : 18,
                                  ),
                                ),
                                border: message.isUser
                                    ? null
                                    : Border.all(color: AppColors.borderSubtle),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.shadowSoft,
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                message.content,
                                style: TextStyle(
                                  color: message.isUser
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                  fontSize: 14,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (message.recommendedProducts.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 118,
                          child: ListView.separated(
                            padding: const EdgeInsets.only(left: 36),
                            scrollDirection: Axis.horizontal,
                            itemCount: message.recommendedProducts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, pIndex) {
                              final item = message.recommendedProducts[pIndex];
                              return SizedBox(
                                width: 220,
                                child: SurfaceCard(
                                  padding: const EdgeInsets.all(12),
                                  borderRadius: 15,
                                  onTap: item.id.isNotEmpty
                                      ? () =>
                                          context.push('/products/${item.id}')
                                      : null,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (item.ocopStar != null)
                                        OcopStarBadge(
                                          stars: item.ocopStar!,
                                          compact: true,
                                        ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          height: 1.25,
                                        ),
                                      ),
                                      const Spacer(),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          if (item.minPrice != null)
                                            Text(
                                              AppFormatters.formatVnd(
                                                item.minPrice!,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.brandPrimary,
                                              ),
                                            ),
                                          const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 16,
                                            color: AppColors.brandPrimary,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (message.suggestedFollowUps.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.only(left: 36),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: message.suggestedFollowUps.map((prompt) {
                              return InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => _send(prompt),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.brandPrimaryTint,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AppColors.brandPrimarySoft,
                                    ),
                                  ),
                                  child: Text(
                                    prompt,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.brandPrimaryDark,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              border: const Border(
                top: BorderSide(color: AppColors.borderSubtle),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadowSoft,
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        maxLength: 500,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        decoration: InputDecoration(
                          fillColor: AppColors.surfaceCanvas,
                          hintText: 'Hỏi về đặc sản OCOP, xuất xứ, quà biếu...',
                          counterText: '',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: const BorderSide(
                              color: AppColors.borderSubtle,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: const BorderSide(
                              color: AppColors.borderSubtle,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: const BorderSide(
                              color: AppColors.brandPrimary,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: _isSending
                          ? AppColors.borderSubtle
                          : AppColors.brandPrimary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _isSending
                            ? null
                            : () => _send(_inputController.text),
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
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
