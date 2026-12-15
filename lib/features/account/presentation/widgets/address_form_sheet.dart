import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_exception.dart';
import '../../data/address_api.dart';
import '../../data/address_models.dart';
import '../../data/location_api.dart';

/// Opens a full-width, roomy bottom sheet for creating or editing a delivery
/// address with searchable Vietnam Province -> Ward selection wired to
/// `GET /locations/provinces` and `GET /locations/wards`.
Future<UserAddressModel?> showAddressFormSheet(
  BuildContext context, {
  UserAddressModel? existing,
  bool defaultChecked = false,
}) {
  return showModalBottomSheet<UserAddressModel>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _AddressFormSheet(
      existing: existing,
      defaultChecked: defaultChecked,
    ),
  );
}

class _AddressFormSheet extends ConsumerStatefulWidget {
  const _AddressFormSheet({
    this.existing,
    required this.defaultChecked,
  });

  final UserAddressModel? existing;
  final bool defaultChecked;

  @override
  ConsumerState<_AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends ConsumerState<_AddressFormSheet> {
  static final RegExp _vnPhoneRegex = RegExp(r'^(0|\+84)[0-9]{9}$');

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _streetController;

  String? _selectedProvinceId;
  String? _selectedProvinceName;
  String? _selectedWardId;
  String? _selectedWardName;
  late bool _isDefault;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.recipientName ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _streetController = TextEditingController(text: existing?.street ?? '');
    _selectedProvinceId = existing?.provinceId;
    _selectedProvinceName =
        (existing != null && existing.province.isNotEmpty)
            ? existing.province
            : null;
    _selectedWardId = existing?.wardId;
    _selectedWardName =
        (existing != null && existing.ward.isNotEmpty) ? existing.ward : null;
    _isDefault = existing?.isDefault ?? widget.defaultChecked;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _streetController.dispose();
    super.dispose();
  }

  Future<void> _pickProvince() async {
    final provincesAsync = ref.read(provincesProvider);
    List<LocationProvinceModel> provinces;
    try {
      provinces = provincesAsync.valueOrNull ??
          await ref.read(provincesProvider.future);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'Không tải được danh sách Tỉnh / Thành phố.',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
      return;
    }

    if (!mounted) {
      return;
    }

    final picked = await _showSearchablePicker<LocationProvinceModel>(
      context: context,
      title: 'Chọn Tỉnh / Thành phố',
      items: provinces,
      labelOf: (item) => item.name,
      selectedId: _selectedProvinceId,
      idOf: (item) => item.id,
    );

    if (picked != null && mounted) {
      setState(() {
        if (_selectedProvinceId != picked.id) {
          _selectedWardId = null;
          _selectedWardName = null;
        }
        _selectedProvinceId = picked.id;
        _selectedProvinceName = picked.name;
      });
    }
  }

  Future<void> _pickWard() async {
    final provinceId = _selectedProvinceId;
    if (provinceId == null || provinceId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn Tỉnh / Thành phố trước.'),
        ),
      );
      return;
    }

    List<LocationWardModel> wards;
    try {
      wards = await ref.read(wardsByProvinceProvider(provinceId).future);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'Không tải được danh sách Phường / Xã.',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
      return;
    }

    if (!mounted) {
      return;
    }

    final picked = await _showSearchablePicker<LocationWardModel>(
      context: context,
      title: 'Chọn Phường / Xã',
      items: wards,
      labelOf: (item) => item.name,
      selectedId: _selectedWardId,
      idOf: (item) => item.id,
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedWardId = picked.id;
        _selectedWardName = picked.name;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_selectedProvinceName == null || _selectedProvinceName!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn Tỉnh / Thành phố.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
      return;
    }
    if (_selectedWardName == null || _selectedWardName!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn Phường / Xã.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final api = ref.read(addressApiProvider);
      final UserAddressModel result;
      if (widget.existing == null) {
        result = await api.createAddress(
          recipientName: _nameController.text,
          phone: _phoneController.text,
          provinceId: _selectedProvinceId,
          wardId: _selectedWardId,
          province: _selectedProvinceName!,
          district: '',
          ward: _selectedWardName!,
          street: _streetController.text,
          isDefault: _isDefault,
        );
      } else {
        result = await api.updateAddress(
          widget.existing!.id,
          recipientName: _nameController.text,
          phone: _phoneController.text,
          provinceId: _selectedProvinceId,
          wardId: _selectedWardId,
          province: _selectedProvinceName!,
          district: widget.existing!.district,
          ward: _selectedWardName!,
          street: _streetController.text,
          isDefault: _isDefault,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(result);
      }
    } on ApiException catch (error) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } catch (_) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể lưu địa chỉ lúc này. Vui lòng thử lại.'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasProvince =
        _selectedProvinceId != null && _selectedProvinceId!.isNotEmpty;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'Thêm địa chỉ giao hàng'
                          : 'Cập nhật địa chỉ giao hàng',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isSaving ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _FieldLabel('Họ và tên người nhận *'),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'Nhập họ và tên',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vui lòng nhập họ và tên'
                    : null,
              ),
              const SizedBox(height: 14),
              const _FieldLabel('Số điện thoại *'),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'Ví dụ: 0912345678',
                ),
                validator: (v) {
                  final trimmed = v?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Vui lòng nhập số điện thoại';
                  }
                  if (!_vnPhoneRegex.hasMatch(trimmed)) {
                    return 'Số điện thoại Việt Nam chưa đúng định dạng';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              const _FieldLabel('Tỉnh / Thành phố *'),
              _PickerTriggerField(
                value: _selectedProvinceName,
                placeholder: 'Chạm để chọn Tỉnh / Thành phố',
                onTap: _pickProvince,
              ),
              const SizedBox(height: 14),
              const _FieldLabel('Phường / Xã *'),
              _PickerTriggerField(
                value: _selectedWardName,
                placeholder: hasProvince
                    ? 'Chạm để chọn Phường / Xã'
                    : 'Chọn tỉnh / thành trước',
                enabled: hasProvince,
                onTap: _pickWard,
              ),
              const SizedBox(height: 14),
              const _FieldLabel('Số nhà, tên đường *'),
              TextFormField(
                controller: _streetController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'Ví dụ: 123 Đường Nguyễn Huệ',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vui lòng nhập số nhà, tên đường'
                    : null,
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: AppColors.brandPrimary,
                title: const Text(
                  'Đặt làm địa chỉ mặc định',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                value: _isDefault,
                onChanged: (value) => setState(() => _isDefault = value),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _isSaving ? null : _submit,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Lưu địa chỉ'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _PickerTriggerField extends StatelessWidget {
  const _PickerTriggerField({
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.enabled = true,
  });

  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    return Material(
      color: enabled ? AppColors.surfaceCard : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  hasValue ? value! : placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: hasValue
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                    fontWeight: hasValue ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                color: enabled ? AppColors.textSecondary : AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<T?> _showSearchablePicker<T>({
  required BuildContext context,
  required String title,
  required List<T> items,
  required String Function(T item) labelOf,
  required String Function(T item) idOf,
  String? selectedId,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      String keyword = '';
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final filtered = keyword.trim().isEmpty
              ? items
              : items
                  .where(
                    (item) => labelOf(item)
                        .toLowerCase()
                        .contains(keyword.trim().toLowerCase()),
                  )
                  .toList();

          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: TextField(
                    autofocus: false,
                    decoration: const InputDecoration(
                      hintText: 'Tìm nhanh...',
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                    ),
                    onChanged: (v) => setSheetState(() => keyword = v),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'Không tìm thấy kết quả phù hợp.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1, indent: 16),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            final isSelected = idOf(item) == selectedId;
                            return ListTile(
                              title: Text(
                                labelOf(item),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: isSelected
                                      ? AppColors.brandPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              trailing: isSelected
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: AppColors.brandPrimary,
                                      size: 20,
                                    )
                                  : null,
                              onTap: () => Navigator.of(context).pop(item),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
