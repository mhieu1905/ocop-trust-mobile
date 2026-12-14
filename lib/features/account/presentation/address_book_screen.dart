import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../data/address_api.dart';
import '../data/address_models.dart';

/// Delivery address book screen wired to `GET/POST/PATCH/DELETE /me/addresses`.
class AddressBookScreen extends ConsumerStatefulWidget {
  const AddressBookScreen({super.key});

  @override
  ConsumerState<AddressBookScreen> createState() => _AddressBookScreenState();
}

class _AddressBookScreenState extends ConsumerState<AddressBookScreen> {
  Future<void> _openAddressForm({UserAddressModel? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.recipientName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final provinceCtrl = TextEditingController(text: existing?.province ?? '');
    final districtCtrl = TextEditingController(text: existing?.district ?? '');
    final wardCtrl = TextEditingController(text: existing?.ward ?? '');
    final streetCtrl = TextEditingController(text: existing?.street ?? '');
    bool isDefault = existing?.isDefault ?? false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        bool saving = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Thêm địa chỉ mới' : 'Cập nhật địa chỉ',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Tên người nhận'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Bắt buộc' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration:
                            const InputDecoration(labelText: 'Số điện thoại'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Bắt buộc' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: provinceCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tỉnh / Thành phố',
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Bắt buộc' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: districtCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Quận / Huyện'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Bắt buộc' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: wardCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Phường / Xã'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Bắt buộc' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: streetCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Số nhà, tên đường',
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Bắt buộc' : null,
                      ),
                      const SizedBox(height: 6),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: AppColors.brandPrimary,
                        title: const Text('Đặt làm địa chỉ mặc định'),
                        value: isDefault,
                        onChanged: (v) =>
                            setDialogState(() => isDefault = v ?? false),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.of(context).pop(false),
                  child: const Text('Hủy'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }
                          setDialogState(() => saving = true);
                          try {
                            final api = ref.read(addressApiProvider);
                            if (existing == null) {
                              await api.createAddress(
                                recipientName: nameCtrl.text,
                                phone: phoneCtrl.text,
                                province: provinceCtrl.text,
                                district: districtCtrl.text,
                                ward: wardCtrl.text,
                                street: streetCtrl.text,
                                isDefault: isDefault,
                              );
                            } else {
                              await api.updateAddress(
                                existing.id,
                                recipientName: nameCtrl.text,
                                phone: phoneCtrl.text,
                                province: provinceCtrl.text,
                                district: districtCtrl.text,
                                ward: wardCtrl.text,
                                street: streetCtrl.text,
                                isDefault: isDefault,
                              );
                            }
                            if (context.mounted) {
                              Navigator.of(context).pop(true);
                            }
                          } on ApiException catch (error) {
                            setDialogState(() => saving = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(error.message),
                                  backgroundColor: AppColors.statusDanger,
                                ),
                              );
                            }
                          }
                        },
                  child: Text(saving ? 'Đang lưu...' : 'Lưu'),
                ),
              ],
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();
    provinceCtrl.dispose();
    districtCtrl.dispose();
    wardCtrl.dispose();
    streetCtrl.dispose();

    if (saved == true && mounted) {
      ref.invalidate(addressesProvider);
    }
  }

  Future<void> _deleteAddress(UserAddressModel address) async {
    try {
      await ref.read(addressApiProvider).deleteAddress(address.id);
      ref.invalidate(addressesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa địa chỉ giao hàng.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final addressesAsync = ref.watch(addressesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Sổ địa chỉ giao hàng')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.brandPrimary,
        foregroundColor: Colors.white,
        elevation: 3,
        onPressed: () => _openAddressForm(),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text(
          'Thêm địa chỉ',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: addressesAsync.when(
        loading: () => const CardListSkeleton(itemCount: 3),
        error: (error, _) => ErrorStateView(
          message: error is ApiException
              ? error.message
              : 'Không thể tải danh sách địa chỉ.',
          onRetry: () => ref.invalidate(addressesProvider),
        ),
        data: (addresses) {
          if (addresses.isEmpty) {
            return EmptyStateView(
              icon: Icons.location_off_outlined,
              title: 'Chưa có địa chỉ nào',
              subtitle:
                  'Thêm địa chỉ nhận hàng để đặt mua nông sản nhanh hơn.',
              actionLabel: 'Thêm địa chỉ đầu tiên',
              onAction: () => _openAddressForm(),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
            itemCount: addresses.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final address = addresses[index];
              return SurfaceCard(
                padding: const EdgeInsets.all(15),
                borderColor: address.isDefault
                    ? AppColors.brandPrimary.withValues(alpha: 0.35)
                    : AppColors.borderSubtle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: address.isDefault
                                ? AppColors.brandPrimarySoft
                                : AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 17,
                            color: address.isDefault
                                ? AppColors.brandPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${address.recipientName} • ${address.phone}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        if (address.isDefault)
                          const StatusPill(
                            label: 'Mặc định',
                            backgroundColor: AppColors.brandPrimarySoft,
                            foregroundColor: AppColors.brandPrimaryDark,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      address.fullAddress,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () =>
                              _openAddressForm(existing: address),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Chỉnh sửa'),
                        ),
                        const SizedBox(width: 4),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.statusDanger,
                          ),
                          onPressed: () => _deleteAddress(address),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                          ),
                          label: const Text('Xóa'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
