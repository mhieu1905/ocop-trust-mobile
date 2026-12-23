import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/media/media_upload_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/inline_character_counter.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../seller_onboarding/data/seller_onboarding_api.dart';
import '../data/seller_channel_api.dart';

const _returnStatuses = {
  'PENDING': 'Chờ phản hồi',
  'WAITING_RETURN': 'Chờ gửi hàng trả',
  'RETURN_SHIPPED': 'Đang gửi hàng trả',
  'ACCEPTED': 'Đã chấp thuận',
  'REJECTED': 'Đã từ chối',
  'DISPUTED': 'Đang khiếu nại',
  'RESOLVED_BY_ADMIN': 'Đã được xử lý',
  'CANCELLED': 'Đã hủy',
};

const _returnReasons = {
  'DAMAGED_PRODUCT': 'Sản phẩm bị hư hỏng',
  'WRONG_PRODUCT': 'Giao sai sản phẩm',
  'EXPIRED_OR_POOR_QUALITY': 'Hết hạn hoặc không đạt chất lượng',
  'MISSING_ITEMS': 'Thiếu hàng',
  'COUNTERFEIT_OCOP': 'Nghi ngờ giả mạo OCOP',
  'OTHER': 'Lý do khác',
};

const _payoutStatuses = {
  'PENDING': 'Chờ quyết toán',
  'COMPLETED': 'Đã quyết toán',
  'CANCELLED': 'Đã hủy',
};

String sellerRecordText(
  SellerRecord record,
  String key, [
  String fallback = '',
]) =>
    record[key]?.toString() ?? fallback;

num sellerRecordNumber(SellerRecord record, String key) =>
    num.tryParse(sellerRecordText(record, key)) ?? 0;

SellerRecord sellerRecordGroup(SellerRecord record, String key) =>
    record[key] is SellerRecord ? record[key] as SellerRecord : {};

List<SellerRecord> sellerRecordList(SellerRecord record, String key) =>
    (record[key] as List?)?.whereType<SellerRecord>().toList() ?? [];

String _date(SellerRecord record, String key) {
  final date = DateTime.tryParse(sellerRecordText(record, key));
  return date == null ? '—' : AppFormatters.formatDate(date);
}

String _money(SellerRecord record, String key) =>
    AppFormatters.formatVnd(sellerRecordNumber(record, key));

extension _OperationLabel on SellerOperation {
  String get label => switch (this) {
        SellerOperation.reviews => 'Đánh giá của khách',
        SellerOperation.returns => 'Trả hàng và hoàn tiền',
        SellerOperation.payouts => 'Đối soát gian hàng',
      };

  Map<String, String> get statuses => switch (this) {
        SellerOperation.reviews => const {},
        SellerOperation.returns => _returnStatuses,
        SellerOperation.payouts => _payoutStatuses,
      };
}

class SellerOperationsScreen extends ConsumerStatefulWidget {
  const SellerOperationsScreen({
    super.key,
    required this.kind,
    this.unreplied = false,
    this.initialStatus,
  });

  final SellerOperation kind;
  final bool unreplied;
  final String? initialStatus;

  @override
  ConsumerState<SellerOperationsScreen> createState() =>
      _SellerOperationsScreenState();
}

class _SellerOperationsScreenState
    extends ConsumerState<SellerOperationsScreen> {
  int _page = 1;
  late String? _status = widget.initialStatus;
  late bool _unreplied = widget.unreplied;
  bool _replying = false;

  Future<void> _reply(SellerRecord review) async {
    if (_replying) return;
    final reply =
        await _prompt(context, 'Trả lời đánh giá', requiredText: true);
    if (reply == null || !mounted || _replying) return;
    setState(() => _replying = true);
    try {
      await ref.read(sellerChannelApiProvider).replyToReview(
            sellerRecordText(review, 'id'),
            reply,
          );
      if (!mounted) return;
      setState(() => _page = 1);
      ref.invalidate(sellerOperationsProvider);
    } catch (_) {
      if (mounted) {
        _showError(context, 'Không thể gửi phản hồi. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _replying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final provider = sellerOperationsProvider(
      (kind: kind, page: _page, status: _status, unreplied: _unreplied),
    );
    return Scaffold(
      appBar: AppBar(title: Text(kind.label)),
      body: Column(
        children: [
          if (kind == SellerOperation.reviews)
            SwitchListTile(
              title: const Text('Chỉ xem đánh giá chưa trả lời'),
              value: _unreplied,
              onChanged: (value) => setState(() {
                _unreplied = value;
                _page = 1;
              }),
            )
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<String>(
                initialValue: _status ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Trạng thái'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Tất cả')),
                  for (final entry in kind.statuses.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _status = value == '' ? null : value;
                  _page = 1;
                }),
              ),
            ),
          Expanded(
            child: ref.watch(provider).when(
                  loading: () => const LoadingStateView(),
                  error: (_, __) => ErrorStateView(
                    message: 'Không thể tải dữ liệu gian hàng.',
                    onRetry: () => ref.invalidate(provider),
                  ),
                  data: (page) => Column(
                    children: [
                      Expanded(
                        child: page.items.isEmpty
                            ? const EmptyStateView(
                                icon: Icons.inbox_outlined,
                                title: 'Chưa có dữ liệu',
                                subtitle:
                                    'Không có mục nào phù hợp với bộ lọc.',
                              )
                            : ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                children: [
                                  for (final item in page.items)
                                    SurfaceCard(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      onTap: kind == SellerOperation.reviews
                                          ? null
                                          : () => context.push(
                                                '${kind.path}/${sellerRecordText(item, 'id')}',
                                              ),
                                      child: _OperationSummary(
                                        kind: kind,
                                        item: item,
                                        onReply: _replying
                                            ? null
                                            : () => _reply(item),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      if (_page > 1 || page.hasNext)
                        SafeArea(
                          top: false,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Trang trước',
                                onPressed: _page > 1
                                    ? () => setState(() => _page--)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Text('Trang $_page'),
                              IconButton(
                                tooltip: 'Trang sau',
                                onPressed: page.hasNext
                                    ? () => setState(() => _page++)
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

class _OperationSummary extends StatelessWidget {
  const _OperationSummary({
    required this.kind,
    required this.item,
    this.onReply,
  });

  final SellerOperation kind;
  final SellerRecord item;
  final VoidCallback? onReply;

  @override
  Widget build(BuildContext context) {
    final order = sellerRecordGroup(item, 'order');
    final reply = sellerRecordText(item, 'sellerReply');
    final (title, subtitle) = switch (kind) {
      SellerOperation.reviews => (
          sellerRecordText(item, 'userName', 'Khách hàng'),
          '${sellerRecordNumber(item, 'rating')} ★ · ${_date(item, 'createdAt')}',
        ),
      SellerOperation.returns => (
          sellerRecordText(order, 'orderNo', 'Yêu cầu trả hàng hoặc hoàn tiền'),
          _money(item, 'requestedAmount'),
        ),
      SellerOperation.payouts => (
          sellerRecordText(item, 'payoutCode', 'Kỳ đối soát'),
          '${_money(item, 'netAmount')} · ${_date(item, 'periodStart')} – ${_date(item, 'periodEnd')}',
        ),
    };
    final status = kind.statuses[sellerRecordText(item, 'status')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        Text(subtitle),
        if (status != null) Text(status),
        if (kind == SellerOperation.reviews) ...[
          if (sellerRecordText(item, 'content').isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(sellerRecordText(item, 'content')),
            ),
          if (reply.isNotEmpty) Text('Gian hàng đã trả lời\n$reply'),
          if (onReply != null && reply.isEmpty)
            TextButton(
              onPressed: onReply,
              child: const Text('Trả lời đánh giá'),
            ),
        ],
      ],
    );
  }
}

class SellerOperationDetailScreen extends ConsumerStatefulWidget {
  const SellerOperationDetailScreen({
    super.key,
    required this.kind,
    required this.id,
  });

  final SellerOperation kind;
  final String id;

  @override
  ConsumerState<SellerOperationDetailScreen> createState() =>
      _SellerOperationDetailState();
}

class _SellerOperationDetailState
    extends ConsumerState<SellerOperationDetailScreen> {
  bool _saving = false;

  Future<void> _updateReturn(String action) async {
    if (_saving) return;
    final title = switch (action) {
      'ACCEPT' => 'Chấp thuận yêu cầu',
      'REJECT' => 'Từ chối yêu cầu',
      _ => 'Xác nhận đã nhận hàng trả',
    };
    final note = action == 'RECEIVE'
        ? await _confirm(context, title)
        : await _prompt(context, title, requiredText: action == 'REJECT');
    if (note == null || !mounted || _saving) return;
    setState(() => _saving = true);
    try {
      final api = ref.read(sellerChannelApiProvider);
      if (action == 'RECEIVE') {
        await api.confirmReturnReceived(widget.id);
      } else {
        await api.respondToReturn(widget.id, action, note);
      }
      if (!mounted) return;
      ref.invalidate(sellerOperationProvider((widget.kind, widget.id)));
      ref.invalidate(sellerOperationsProvider);
      ref.invalidate(sellerOrdersProvider);
    } catch (_) {
      if (mounted) {
        _showError(context, 'Không thể cập nhật yêu cầu. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final provider = sellerOperationProvider((kind, widget.id));
    return Scaffold(
      appBar: AppBar(title: Text(kind.label)),
      body: ref.watch(provider).when(
            loading: () => const LoadingStateView(),
            error: (_, __) => ErrorStateView(
              message: 'Không thể tải chi tiết.',
              onRetry: () => ref.invalidate(provider),
            ),
            data: (item) {
              final status = sellerRecordText(item, 'status');
              final orderId = sellerRecordText(item, 'orderId');
              final reason = _returnReasons[sellerRecordText(item, 'reason')];
              final evidence =
                  (item['evidenceUrls'] as List?)?.whereType<String>() ??
                      const <String>[];
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SurfaceCard(child: _OperationSummary(kind: kind, item: item)),
                  const SizedBox(height: 16),
                  if (kind == SellerOperation.returns) ...[
                    if (reason != null)
                      ListTile(
                        title: const Text('Lý do yêu cầu'),
                        subtitle: Text(reason),
                      ),
                    if (sellerRecordText(item, 'description').isNotEmpty)
                      SurfaceCard(
                        child: Text(sellerRecordText(item, 'description')),
                      ),
                    if (evidence.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final url in evidence)
                            InkWell(
                              onTap: () => showDialog<void>(
                                context: context,
                                builder: (_) => Dialog(
                                  child: InteractiveViewer(
                                    child: _SellerImage(
                                      url: url,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ),
                              child: SizedBox(
                                width: 78,
                                height: 78,
                                child: _SellerImage(url: url),
                              ),
                            ),
                        ],
                      ),
                    if (sellerRecordText(item, 'sellerNote').isNotEmpty)
                      ListTile(
                        title: const Text('Phản hồi của gian hàng'),
                        subtitle: Text(sellerRecordText(item, 'sellerNote')),
                      ),
                    if (sellerRecordText(item, 'returnShippingCode').isNotEmpty)
                      ListTile(
                        title: const Text('Mã vận đơn trả hàng'),
                        subtitle:
                            Text(sellerRecordText(item, 'returnShippingCode')),
                      ),
                    if (sellerRecordText(item, 'adminNote').isNotEmpty)
                      ListTile(
                        title: const Text('Phản hồi từ sàn'),
                        subtitle: Text(sellerRecordText(item, 'adminNote')),
                      ),
                    if (orderId.isNotEmpty)
                      OutlinedButton(
                        onPressed: () =>
                            context.push('/seller/orders/$orderId'),
                        child: const Text('Xem đơn bán'),
                      ),
                    if (status == 'PENDING') ...[
                      FilledButton(
                        onPressed:
                            _saving ? null : () => _updateReturn('ACCEPT'),
                        child: const Text('Chấp thuận yêu cầu'),
                      ),
                      OutlinedButton(
                        onPressed:
                            _saving ? null : () => _updateReturn('REJECT'),
                        child: const Text('Từ chối yêu cầu'),
                      ),
                    ],
                    if (status == 'RETURN_SHIPPED')
                      FilledButton(
                        onPressed:
                            _saving ? null : () => _updateReturn('RECEIVE'),
                        child: const Text('Xác nhận đã nhận hàng trả'),
                      ),
                  ] else ...[
                    ListTile(
                      title: const Text('Tổng tiền bán'),
                      trailing: Text(_money(item, 'grossAmount')),
                    ),
                    ListTile(
                      title: const Text('Phí nền tảng'),
                      trailing: Text(_money(item, 'platformFee')),
                    ),
                    AppSectionHeader(
                      title: 'Đơn trong kỳ',
                      subtitle: '${sellerRecordNumber(item, 'orderCount')} đơn',
                    ),
                    for (final order in sellerRecordList(item, 'orders'))
                      ListTile(
                        title: Text(sellerRecordText(order, 'orderNo')),
                        subtitle: Text(_money(order, 'netAmount')),
                      ),
                  ],
                ],
              );
            },
          ),
    );
  }
}

class SellerShopEditorScreen extends ConsumerWidget {
  const SellerShopEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Hồ sơ gian hàng')),
        body: ref.watch(sellerShopProvider).when(
              loading: () => const LoadingStateView(),
              error: (_, __) => ErrorStateView(
                message: 'Không thể tải hồ sơ gian hàng.',
                onRetry: () => ref.invalidate(sellerShopProvider),
              ),
              data: (shop) => _SellerShopForm(shop: shop),
            ),
      );
}

class _SellerShopForm extends ConsumerStatefulWidget {
  const _SellerShopForm({required this.shop});
  final SellerRecord shop;

  @override
  ConsumerState<_SellerShopForm> createState() => _SellerShopFormState();
}

class _SellerShopFormState extends ConsumerState<_SellerShopForm> {
  final _form = GlobalKey<FormState>();
  late String _name = sellerRecordText(widget.shop, 'name');
  late String _description = sellerRecordText(widget.shop, 'description');
  late final _nameController = TextEditingController(text: _name);

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool _saving = false;
  UploadedMediaResult? _logo;
  UploadedMediaResult? _cover;

  Future<void> _pickShopImage({required bool isCover}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      final uploaded =
          await ref.read(mediaUploadServiceProvider).uploadPickedImage(
                file: file,
                purpose: MediaPurpose.shopAsset,
              );
      if (!mounted) return;
      setState(() {
        if (isCover) {
          _cover = uploaded;
        } else {
          _logo = uploaded;
        }
      });
    } catch (_) {
      if (mounted) _showError(context, 'Không thể tải ảnh. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    setState(() => _saving = true);
    try {
      await ref.read(sellerChannelApiProvider).updateShop(
            name: _name,
            description: _description,
            logoMediaId: _logo?.id,
            coverMediaId: _cover?.id,
          );
      if (!mounted) return;
      context.pop();
      ref.invalidate(sellerShopProvider);
      ref.invalidate(sellerApplicationStatusProvider);
    } catch (_) {
      if (mounted) {
        _showError(context, 'Không thể lưu hồ sơ. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: _SellerImage(
                    url: _cover?.url ??
                        sellerRecordText(widget.shop, 'coverUrl'),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.brandPrimarySoft,
                  foregroundColor: AppColors.brandPrimaryDark,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: _saving ? null : () => _pickShopImage(isCover: true),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Đổi ảnh bìa'),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.brandPrimaryTint,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.brandPrimary.withValues(alpha: 0.28),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadowSoft,
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(4),
                  child: ClipOval(
                    child: _SellerImage(
                      url: _logo?.url ??
                          sellerRecordText(widget.shop, 'logoUrl'),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Logo gian hàng',
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.brandPrimarySoft,
                          foregroundColor: AppColors.brandPrimaryDark,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        onPressed: _saving
                            ? null
                            : () => _pickShopImage(isCover: false),
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Đổi logo'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Tên gian hàng',
                counterText: '',
                suffixIcon: InlineCharacterCounter(
                    controller: _nameController, maxLength: 200),
              ),
              maxLength: 200,
              enabled: !_saving,
              validator: (value) => value?.trim().isNotEmpty == true
                  ? null
                  : 'Vui lòng nhập tên gian hàng.',
              onSaved: (value) => _name = value!.trim(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _description,
              decoration:
                  const InputDecoration(labelText: 'Giới thiệu gian hàng'),
              maxLines: 5,
              enabled: !_saving,
              onSaved: (value) => _description = value!.trim(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Đang lưu…' : 'Lưu thay đổi'),
            ),
          ],
        ),
      );
}

class _SellerImage extends StatelessWidget {
  const _SellerImage({required this.url, this.fit = BoxFit.cover});

  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => url.isEmpty
      ? const Icon(Icons.image_outlined)
      : CachedNetworkImage(
          imageUrl: url,
          fit: fit,
          errorWidget: (_, __, ___) => const Icon(Icons.broken_image_outlined),
        );
}

void _showError(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<String?> _confirm(BuildContext context, String title) =>
    showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );

Future<String?> _prompt(
  BuildContext context,
  String title, {
  required bool requiredText,
}) {
  final form = GlobalKey<FormState>();
  var note = '';
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Form(
        key: form,
        child: TextFormField(
          autofocus: true,
          maxLines: 3,
          maxLength: 1000,
          decoration: const InputDecoration(labelText: 'Nội dung phản hồi'),
          onChanged: (value) => note = value.trim(),
          validator: (_) =>
              requiredText && note.isEmpty ? 'Vui lòng nhập nội dung.' : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Quay lại'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(context, note);
          },
          child: const Text('Gửi phản hồi'),
        ),
      ],
    ),
  );
}
