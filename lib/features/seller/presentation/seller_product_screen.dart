import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/media/media_upload_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/inline_character_counter.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../data/seller_channel_api.dart';
import 'seller_channel_screen.dart';

class SellerProductScreen extends ConsumerStatefulWidget {
  const SellerProductScreen({super.key, required this.id, this.edit = false});

  final String id;
  final bool edit;

  @override
  ConsumerState<SellerProductScreen> createState() =>
      _SellerProductScreenState();
}

class _SellerProductScreenState extends ConsumerState<SellerProductScreen> {
  bool _submitting = false;

  Future<void> _submit(SellerProduct entry) async {
    if (_submitting) return;
    final product = entry.product;
    if ((product.ocopCertificateNo?.isNotEmpty != true) ||
        (product.ocopCertificateIssuer?.isNotEmpty != true) ||
        (entry.certificateUrl?.isNotEmpty != true) ||
        (product.ocopCertificateExpiresAt?.isNotEmpty != true)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng bổ sung đầy đủ chứng nhận OCOP trước khi gửi duyệt.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(sellerChannelApiProvider).submitProduct(widget.id);
      if (!mounted) return;
      ref.invalidate(sellerProductProvider(widget.id));
      ref.invalidate(sellerProductsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi sản phẩm để xét duyệt.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            switch (error.errorCode) {
              'OCOP_CERTIFICATE_EXPIRED' => 'Chứng nhận OCOP đã hết hạn.',
              _ => 'Không thể gửi duyệt sản phẩm. Vui lòng kiểm tra lại hồ sơ.',
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = sellerProductProvider(widget.id);
    return ref.watch(provider).when(
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Sản phẩm')),
            body: const LoadingStateView(),
          ),
          error: (_, __) => Scaffold(
            appBar: AppBar(title: const Text('Sản phẩm')),
            body: ErrorStateView(
              message: 'Không thể tải thông tin sản phẩm.',
              onRetry: () => ref.invalidate(provider),
            ),
          ),
          data: (entry) {
            if (widget.edit && entry.canEdit) {
              return SellerProductEditor(entry: entry);
            }
            final product = entry.product;
            return Scaffold(
              appBar: AppBar(title: const Text('Chi tiết sản phẩm')),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (product.mediaUrls.isNotEmpty)
                    _ProductImages(images: product.mediaUrls),
                  const SizedBox(height: 12),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          sellerProductStatuses[entry.status] ??
                              'Chưa rõ trạng thái',
                        ),
                        if (entry.reviewNote?.isNotEmpty == true)
                          Text('Phản hồi xét duyệt: ${entry.reviewNote}'),
                        const SizedBox(height: 12),
                        Text(
                          '${product.ocopStar} sao OCOP · ${product.originProvince}',
                        ),
                        if (product.isPreOrder)
                          Text(
                            'Hàng đặt trước · Chuẩn bị ${product.preOrderLeadDays ?? 2} ngày',
                          ),
                        Text(product.originLocation),
                        if (product.description?.isNotEmpty == true)
                          Text(product.description!),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quy cách',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final variant in product.variants)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(variant.name),
                            subtitle: Text(
                              '${AppFormatters.formatVnd(variant.price)} · Tồn kho ${variant.stock}',
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (entry.canEdit) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => context
                              .push('/seller/products/${widget.id}/edit'),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Chỉnh sửa'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _submitting ? null : () => _submit(entry),
                      child: Text(_submitting ? 'Đang gửi…' : 'Gửi xét duyệt'),
                    ),
                  ],
                ],
              ),
            );
          },
        );
  }
}

class SellerProductEditor extends ConsumerStatefulWidget {
  const SellerProductEditor({super.key, this.entry});

  final SellerProduct? entry;

  @override
  ConsumerState<SellerProductEditor> createState() =>
      _SellerProductEditorState();
}

class _SellerProductEditorState extends ConsumerState<SellerProductEditor> {
  final _form = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _dateFormat = DateFormat('yyyy-MM-dd');
  late final Map<String, TextEditingController> _fields;
  late final Map<String, String> _originalFields;
  late final List<_VariantEditor> _variants;
  late final List<String> _existingImages;
  final List<UploadedMediaResult> _uploadedImages = [];
  UploadedMediaResult? _certificate;
  String? _categoryId;
  late int _stars;
  late bool _isPreOrder;
  late final TextEditingController _preOrderLeadDaysController;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final product = widget.entry?.product;
    _categoryId = product?.categoryId;
    _stars = product?.ocopStar ?? 3;
    _isPreOrder = product?.isPreOrder ?? false;
    _preOrderLeadDaysController = TextEditingController(
      text: (product?.preOrderLeadDays ?? 7).toString(),
    );
    _originalFields = {
      'name': product?.name ?? '',
      'description': product?.description ?? '',
      'originProvince': product?.originProvince ?? '',
      'originLocation': product?.originLocation ?? '',
      'originStory': product?.originStory ?? '',
      'manufactureDate': _dateOnly(product?.manufactureDate),
      'shelfLifeMonths': product?.shelfLifeMonths.toString() ?? '',
      'standard': product?.standard ?? '',
      'ocopCertificateNo': product?.ocopCertificateNo ?? '',
      'ocopCertificateIssuer': product?.ocopCertificateIssuer ?? '',
      'ocopCertificateExpiresAt': _dateOnly(product?.ocopCertificateExpiresAt),
    };
    _fields = _originalFields.map(
      (key, value) => MapEntry(key, TextEditingController(text: value)),
    );
    _existingImages = [...?product?.mediaUrls];
    _variants = [
      for (final variant in product?.variants ?? <ProductVariantModel>[])
        _VariantEditor(variant),
    ];
    if (_variants.isEmpty) _variants.add(_VariantEditor(null));
  }

  String _dateOnly(String? value) => value?.split('T').first ?? '';

  @override
  void dispose() {
    _preOrderLeadDaysController.dispose();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    for (final variant in _variants) {
      variant.dispose();
    }
    super.dispose();
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _chooseDate(String field) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final controller = _fields[field]!;
    final selected = DateTime.tryParse(controller.text) ?? today;
    final first = DateTime(1900);
    final last = DateTime(today.year + 50);
    final date = await showDatePicker(
      context: context,
      helpText: field == 'manufactureDate'
          ? 'Chọn ngày sản xuất'
          : 'Chọn ngày hết hạn chứng nhận',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
      fieldLabelText: 'Ngày',
      errorFormatText: 'Ngày không hợp lệ.',
      errorInvalidText: 'Ngày nằm ngoài khoảng cho phép.',
      initialDate:
          selected.isBefore(first) || selected.isAfter(last) ? today : selected,
      firstDate: first,
      lastDate: last,
    );
    if (!mounted || date == null) return;
    setState(() => controller.text = _dateFormat.format(date));
  }

  Future<void> _upload({bool certificate = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picker = _picker;
      final service = ref.read(mediaUploadServiceProvider);
      final List<XFile> images;
      if (certificate) {
        final image = await picker.pickImage(source: ImageSource.gallery);
        images = [if (image != null) image];
      } else {
        images = await picker.pickMultiImage();
      }
      for (final image in images) {
        if (!mounted) return;
        final result = await service.uploadPickedImage(
          file: image,
          purpose:
              certificate ? MediaPurpose.ocopCertificate : MediaPurpose.product,
        );
        if (!mounted) return;
        setState(() {
          if (certificate) {
            _certificate = result;
          } else {
            _uploadedImages.add(result);
          }
        });
      }
    } on Exception {
      if (mounted) {
        _notify('Không thể tải ảnh. Vui lòng thử lại với ảnh dưới 10 MB.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    if (!_form.currentState!.validate()) {
      _notify('Vui lòng kiểm tra các trường được đánh dấu trong biểu mẫu.');
      return;
    }
    final product = widget.entry?.product;
    final data = <String, Object?>{};
    for (final entry in _fields.entries) {
      final value = entry.value.text.trim();
      if (product != null && value == _originalFields[entry.key]) continue;
      if (product == null && value.isEmpty) continue;
      data[entry.key] = switch (entry.key) {
        'shelfLifeMonths' => int.parse(value),
        'ocopCertificateExpiresAt' => value.isEmpty ? null : value,
        _ => value,
      };
    }
    if (product?.categoryId != _categoryId) data['categoryId'] = _categoryId;
    if (product?.ocopStar != _stars) data['ocopStar'] = _stars;
    final parsedLeadDays = _isPreOrder
        ? int.tryParse(_preOrderLeadDaysController.text.trim())
        : null;
    if (product == null ||
        product.isPreOrder != _isPreOrder ||
        product.preOrderLeadDays != parsedLeadDays) {
      data['isPreOrder'] = _isPreOrder;
      data['preOrderLeadDays'] = parsedLeadDays;
    }
    if (_certificate != null) data['ocopCertificateMediaId'] = _certificate!.id;
    if (_uploadedImages.isNotEmpty ||
        _existingImages.length != (product?.mediaUrls.length ?? 0)) {
      data['mediaUrls'] = _existingImages;
      data['mediaIds'] = _uploadedImages.map((image) => image.id).toList();
    }

    final variants = _variants
        .map((variant) => variant.payload())
        .where((payload) => payload.isNotEmpty)
        .toList();
    if (variants.isNotEmpty) data['variants'] = variants;
    if (data.isEmpty) {
      context.pop();
      return;
    }

    setState(() => _busy = true);
    try {
      final id = await ref
          .read(sellerChannelApiProvider)
          .saveProduct(product?.id, data);
      if (!mounted) return;
      ref.invalidate(sellerProductsProvider);
      ref.invalidate(sellerProductProvider(id));
      if (product == null) {
        _notify('Đã lưu bản nháp sản phẩm.');
        context.pushReplacement('/seller/products/$id');
      } else {
        _notify('Đã lưu thay đổi.');
        context.pop();
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      _notify(
        switch (error.errorCode) {
          'PRODUCT_CANNOT_EDIT_APPROVED' =>
            'Trạng thái sản phẩm đã thay đổi. Vui lòng tải lại.',
          'OCOP_CERTIFICATE_EXPIRED' => 'Chứng nhận OCOP đã hết hạn.',
          'INVALID_PRE_ORDER_LEAD_DAYS' =>
            'Số ngày chuẩn bị hàng đặt trước phải từ 2 đến 30 ngày.',
          _ => 'Không thể lưu sản phẩm. Vui lòng kiểm tra lại thông tin.',
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removeVariant(int index) {
    final variant = _variants[index];
    setState(() => _variants.removeAt(index));
    WidgetsBinding.instance.addPostFrameCallback((_) => variant.dispose());
  }

  Widget _field(
    String field,
    String label, {
    bool required = false,
    int? maxLength,
    bool integer = false,
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _fields[field],
        enabled: !_busy,
        maxLength: maxLength,
        maxLines: lines,
        keyboardType: integer ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          counterText: maxLength == null ? null : '',
          suffixIcon: maxLength == null
              ? null
              : InlineCharacterCounter(
                  controller: _fields[field]!,
                  maxLength: maxLength,
                ),
        ),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (required && text.isEmpty) return 'Vui lòng nhập thông tin.';
          if (integer && (int.tryParse(text) ?? 0) < 1) {
            return 'Vui lòng nhập số nguyên dương.';
          }
          return null;
        },
      ),
    );
  }

  Widget _dateField(String field, String label, {bool required = false}) {
    final value = DateTime.tryParse(_fields[field]!.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: ValueKey((field, value)),
        initialValue: value == null ? '' : AppFormatters.formatDate(value),
        readOnly: true,
        enabled: !_busy,
        onTap: () => _chooseDate(field),
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        validator: (_) =>
            required && value == null ? 'Vui lòng chọn ngày.' : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    final title = widget.entry == null ? 'Thêm sản phẩm' : 'Chỉnh sửa sản phẩm';

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: categories.when(
          loading: () => const LoadingStateView(),
          error: (_, __) => ErrorStateView(
            message: 'Không thể tải danh mục sản phẩm.',
            onRetry: () => ref.invalidate(categoriesProvider),
          ),
          data: (tree) => _buildForm(context, tree),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, List<CategoryModel> tree) {
    final categories = <String, String>{};
    void addCategories(List<CategoryModel> nodes, [String prefix = '']) {
      for (final node in nodes.where((node) => node.isActive)) {
        categories[node.id] = '$prefix${node.name}';
        addCategories(node.children, '${categories[node.id]} / ');
      }
    }

    addCategories(tree);
    if (widget.entry case final entry?) {
      categories.putIfAbsent(
        entry.product.categoryId,
        () => entry.product.categoryName ?? 'Danh mục hiện tại',
      );
    }
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return SafeArea(
      top: false,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field('name', 'Tên sản phẩm', required: true, maxLength: 255),
              DropdownButtonFormField<String>(
                initialValue:
                    categories.containsKey(_categoryId) ? _categoryId : null,
                isExpanded: true,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: const InputDecoration(labelText: 'Danh mục'),
                items: [
                  for (final entry in categories.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                validator: (value) =>
                    value == null ? 'Vui lòng chọn danh mục.' : null,
                onChanged: _busy ? null : (value) => _categoryId = value,
              ),
              const SizedBox(height: 12),
              _field('description', 'Mô tả', lines: 3),
              SurfaceCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hàng đặt trước (Pre-order)',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Bật nếu nông sản cần thời gian chuẩn bị trước khi giao (2–30 ngày).',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Switch.adaptive(
                          value: _isPreOrder,
                          onChanged: _busy
                              ? null
                              : (value) => setState(() => _isPreOrder = value),
                        ),
                      ],
                    ),
                    if (_isPreOrder)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 2),
                        child: TextFormField(
                          controller: _preOrderLeadDaysController,
                          enabled: !_busy,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Số ngày chuẩn bị (2 – 30 ngày)',
                          ),
                          validator: (value) {
                            if (!_isPreOrder) return null;
                            final days = int.tryParse(value?.trim() ?? '');
                            if (days == null || days < 2 || days > 30) {
                              return 'Vui lòng nhập số nguyên từ 2 đến 30 ngày.';
                            }
                            return null;
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('Ảnh sản phẩm', style: titleStyle),
              const SizedBox(height: 8),
              _ProductImages(
                images: [
                  ..._existingImages,
                  ..._uploadedImages.map((image) => image.url),
                ],
                onRemove: _busy
                    ? null
                    : (index) => setState(() {
                          if (index < _existingImages.length) {
                            _existingImages.removeAt(index);
                          } else {
                            _uploadedImages
                                .removeAt(index - _existingImages.length);
                          }
                        }),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _upload(),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Thêm ảnh sản phẩm'),
              ),
              const SizedBox(height: 16),
              Text('Nguồn gốc và chứng nhận OCOP', style: titleStyle),
              const SizedBox(height: 8),
              _field(
                'originProvince',
                'Tỉnh hoặc thành phố',
                required: true,
                maxLength: 100,
              ),
              _field('originLocation', 'Địa điểm sản xuất', required: true),
              _field('originStory', 'Câu chuyện nguồn gốc', lines: 3),
              _dateField('manufactureDate', 'Ngày sản xuất', required: true),
              _field(
                'shelfLifeMonths',
                'Hạn sử dụng (tháng)',
                required: true,
                integer: true,
              ),
              _field('standard', 'Tiêu chuẩn chất lượng'),
              DropdownButtonFormField<int>(
                initialValue: _stars,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: const InputDecoration(labelText: 'Hạng OCOP'),
                items: [
                  for (final stars in [3, 4, 5])
                    DropdownMenuItem(value: stars, child: Text('$stars sao')),
                ],
                onChanged: _busy ? null : (value) => _stars = value!,
              ),
              const SizedBox(height: 12),
              _field('ocopCertificateNo', 'Số chứng nhận OCOP', maxLength: 100),
              _field(
                'ocopCertificateIssuer',
                'Đơn vị cấp chứng nhận',
                maxLength: 255,
              ),
              _dateField('ocopCertificateExpiresAt', 'Ngày hết hạn chứng nhận'),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _upload(certificate: true),
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(
                  _certificate != null ||
                          widget.entry?.certificateUrl?.isNotEmpty == true
                      ? 'Đổi ảnh chứng nhận'
                      : 'Tải ảnh chứng nhận',
                ),
              ),
              if (_certificate != null)
                const Text('Ảnh chứng nhận đã được tải lên.'),
              const SizedBox(height: 16),
              Text('Quy cách và tồn kho', style: titleStyle),
              const SizedBox(height: 8),
              for (var index = 0; index < _variants.length; index++)
                Padding(
                  key: ObjectKey(_variants[index]),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _variants[index].build(
                    index,
                    enabled: !_busy,
                    onRemove: !_busy &&
                            _variants.length > 1 &&
                            _variants[index].original == null
                        ? () => _removeVariant(index)
                        : null,
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() => _variants.add(_VariantEditor(null))),
                icon: const Icon(Icons.add),
                label: const Text('Thêm quy cách'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(
                  _busy
                      ? 'Đang xử lý…'
                      : widget.entry == null
                          ? 'Lưu bản nháp'
                          : 'Lưu thay đổi',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImages extends StatelessWidget {
  const _ProductImages({required this.images, this.onRemove});

  final List<String> images;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: images.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) => Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: images[index],
                width: 104,
                height: 104,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const SizedBox.square(
                  dimension: 104,
                  child: Icon(Icons.image_outlined),
                ),
              ),
            ),
            if (onRemove != null)
              Positioned(
                right: 0,
                top: 0,
                child: IconButton.filled(
                  tooltip: 'Bỏ ảnh',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => onRemove!(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VariantEditor {
  _VariantEditor(this.original) {
    fields = {
      'name': TextEditingController(text: original?.name),
      'sku': TextEditingController(text: original?.sku),
      'price': TextEditingController(text: original?.price.toString()),
      'stock': TextEditingController(text: original?.stock.toString()),
      'weightGram':
          TextEditingController(text: original?.weightGram.toString()),
    };
  }

  final ProductVariantModel? original;
  late final Map<String, TextEditingController> fields;

  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
  }

  Map<String, Object?> payload() {
    final originalValues = {
      'name': original?.name,
      'sku': original?.sku ?? '',
      'price': original?.price,
      'stock': original?.stock,
      'weightGram': original?.weightGram,
    };
    final values = <String, Object?>{};
    for (final entry in fields.entries) {
      final text = entry.value.text.trim();
      final Object? value = switch (entry.key) {
        'price' => num.tryParse(text),
        'stock' || 'weightGram' => int.tryParse(text),
        _ => text,
      };
      if (value != null && value != originalValues[entry.key]) {
        values[entry.key] = value;
      }
    }
    if (values.isNotEmpty && original != null) values['id'] = original!.id;
    return values;
  }

  Widget build(
    int index, {
    required bool enabled,
    VoidCallback? onRemove,
  }) {
    const labels = {
      'name': 'Tên quy cách',
      'sku': 'Mã SKU',
      'price': 'Giá bán (đ)',
      'stock': 'Tồn kho',
      'weightGram': 'Khối lượng (g)',
    };
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Quy cách ${index + 1}')),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Bỏ quy cách',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          for (final entry in labels.entries)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextFormField(
                controller: fields[entry.key],
                enabled: enabled,
                maxLength: switch (entry.key) {
                  'name' => 100,
                  'sku' => 64,
                  _ => null,
                },
                keyboardType: entry.key == 'name' || entry.key == 'sku'
                    ? TextInputType.text
                    : TextInputType.number,
                decoration: InputDecoration(
                  labelText: entry.value,
                  counterText: '',
                  suffixIcon: entry.key == 'name' || entry.key == 'sku'
                      ? InlineCharacterCounter(
                          controller: fields[entry.key]!,
                          maxLength: entry.key == 'name' ? 100 : 64)
                      : null,
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (entry.key == 'sku') return null;
                  if (entry.key == 'name') {
                    return text.isEmpty ? 'Vui lòng nhập tên quy cách.' : null;
                  }
                  if (entry.key == 'weightGram' && text.isEmpty) return null;
                  final number = entry.key == 'price'
                      ? num.tryParse(text)
                      : int.tryParse(text);
                  if (number == null || !number.isFinite || number < 0) {
                    return 'Vui lòng nhập số hợp lệ.';
                  }
                  return null;
                },
              ),
            ),
        ],
      ),
    );
  }
}
