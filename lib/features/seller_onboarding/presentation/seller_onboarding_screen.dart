import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/media/media_upload_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../account/data/location_api.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/seller_onboarding_api.dart';
import '../data/seller_onboarding_models.dart';

/// Seller onboarding screen wired to `GET /seller/status`,
/// `POST /seller/register`, and `PUT /seller/application`.
class SellerOnboardingScreen extends ConsumerStatefulWidget {
  const SellerOnboardingScreen({super.key});

  @override
  ConsumerState<SellerOnboardingScreen> createState() =>
      _SellerOnboardingScreenState();
}

class _SellerOnboardingScreenState
    extends ConsumerState<SellerOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _legalNameCtrl = TextEditingController();
  final _taxCodeCtrl = TextEditingController();
  final _shopNameCtrl = TextEditingController();
  final _shopDescriptionCtrl = TextEditingController();
  final _shopPhoneCtrl = TextEditingController();
  final _contactNameCtrl = TextEditingController();
  final _detailAddressCtrl = TextEditingController();
  final _bankNameCtrl = TextEditingController();
  final _bankAccountNumberCtrl = TextEditingController();
  final _bankAccountHolderCtrl = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  SellerEntityType? _sellerType;
  String? _selectedProvinceId;
  String _selectedProvinceName = '';
  String? _selectedWardId;
  String _selectedWardName = '';
  String? _businessLicenseMediaId;
  String? _businessLicensePreviewUrl;
  bool _isUploadingLicense = false;
  bool _isSubmitting = false;
  bool _prefilledFromStatus = false;

  @override
  void dispose() {
    _legalNameCtrl.dispose();
    _taxCodeCtrl.dispose();
    _shopNameCtrl.dispose();
    _shopDescriptionCtrl.dispose();
    _shopPhoneCtrl.dispose();
    _contactNameCtrl.dispose();
    _detailAddressCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccountNumberCtrl.dispose();
    _bankAccountHolderCtrl.dispose();
    super.dispose();
  }

  void _prefillIfNeeded(SellerApplicationStatusModel status) {
    if (_prefilledFromStatus) {
      return;
    }
    _prefilledFromStatus = true;

    final user = ref.read(authControllerProvider).user;
    if (!status.hasProfile) {
      if (user != null) {
        if (_legalNameCtrl.text.isEmpty && user.fullName.isNotEmpty) {
          _legalNameCtrl.text = user.fullName;
        }
        if (_contactNameCtrl.text.isEmpty && user.fullName.isNotEmpty) {
          _contactNameCtrl.text = user.fullName;
        }
        if (_shopPhoneCtrl.text.isEmpty && (user.phone ?? '').isNotEmpty) {
          _shopPhoneCtrl.text = user.phone!;
        }
        if (_bankNameCtrl.text.isEmpty && (user.bankName ?? '').isNotEmpty) {
          _bankNameCtrl.text = user.bankName!;
        }
        if (_bankAccountNumberCtrl.text.isEmpty &&
            (user.bankAccountNumber ?? '').isNotEmpty) {
          _bankAccountNumberCtrl.text = user.bankAccountNumber!;
        }
        if (_bankAccountHolderCtrl.text.isEmpty &&
            (user.bankAccountName ?? '').isNotEmpty) {
          _bankAccountHolderCtrl.text = user.bankAccountName!;
        }
      }
      return;
    }

    _sellerType = SellerEntityType.fromApi(status.sellerType);
    _legalNameCtrl.text = status.legalName ?? '';
    _taxCodeCtrl.text = status.taxCode ?? '';
    _businessLicensePreviewUrl = status.businessLicenseUrl;
    _bankNameCtrl.text = status.bankName ?? '';
    _bankAccountNumberCtrl.text = status.bankAccountNumber ?? '';
    _bankAccountHolderCtrl.text = status.bankAccountHolder ?? '';

    final shop = status.shop;
    if (shop != null) {
      _shopNameCtrl.text = shop.name;
      _shopDescriptionCtrl.text = shop.description ?? '';
      _shopPhoneCtrl.text = shop.phone;
      _contactNameCtrl.text = shop.contactName;
      _detailAddressCtrl.text = shop.detailAddress;
      _selectedProvinceId = shop.provinceId;
      _selectedProvinceName = shop.province;
      _selectedWardId = shop.wardId;
      _selectedWardName = shop.ward;
    }
  }

  Future<void> _pickAndUploadLicense() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) {
      return;
    }

    setState(() => _isUploadingLicense = true);
    try {
      final uploaded = await ref.read(mediaUploadServiceProvider).uploadPickedImage(
            file: picked,
            purpose: MediaPurpose.businessLicense,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _businessLicenseMediaId = uploaded.id;
        _businessLicensePreviewUrl = uploaded.url;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã tải lên ảnh giấy phép kinh doanh.')),
      );
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể tải ảnh giấy phép. Vui lòng thử lại.'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingLicense = false);
      }
    }
  }

  Future<void> _openProvincePicker() async {
    try {
      final provinces = await ref.read(provincesProvider.future);
      if (!mounted) {
        return;
      }
      final selected = await _showSearchablePicker<LocationProvinceModel>(
        title: 'Chọn Tỉnh / Thành phố',
        items: provinces,
        itemLabel: (item) => item.name,
        selectedId: _selectedProvinceId,
        itemId: (item) => item.id,
      );
      if (selected != null && mounted) {
        setState(() {
          if (_selectedProvinceId != selected.id) {
            _selectedWardId = null;
            _selectedWardName = '';
          }
          _selectedProvinceId = selected.id;
          _selectedProvinceName = selected.name;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể tải danh sách Tỉnh / Thành phố.'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  Future<void> _openWardPicker() async {
    final provinceId = _selectedProvinceId;
    if (provinceId == null || provinceId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn Tỉnh / Thành phố trước.')),
      );
      return;
    }

    try {
      final wards = await ref.read(wardsByProvinceProvider(provinceId).future);
      if (!mounted) {
        return;
      }
      final selected = await _showSearchablePicker<LocationWardModel>(
        title: 'Chọn Phường / Xã',
        items: wards,
        itemLabel: (item) => item.name,
        selectedId: _selectedWardId,
        itemId: (item) => item.id,
      );
      if (selected != null && mounted) {
        setState(() {
          _selectedWardId = selected.id;
          _selectedWardName = selected.name;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể tải danh sách Phường / Xã.'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  Future<T?> _showSearchablePicker<T>({
    required String title,
    required List<T> items,
    required String Function(T) itemLabel,
    required String Function(T) itemId,
    String? selectedId,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        var query = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final normalizedQuery = query.trim().toLowerCase();
            final filtered = normalizedQuery.isEmpty
                ? items
                : items
                    .where(
                      (item) =>
                          itemLabel(item).toLowerCase().contains(normalizedQuery),
                    )
                    .toList();

            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.72,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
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
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (value) =>
                          setSheetState(() => query = value),
                    ),
                  ),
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
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              final isSelected = itemId(item) == selectedId;
                              return ListTile(
                                title: Text(
                                  itemLabel(item),
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? AppColors.brandPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: AppColors.brandPrimary,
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

  Future<void> _submitForm({required bool isResubmit}) async {
    final sellerType = _sellerType;
    if (sellerType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn loại hình kinh doanh.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if ((_selectedProvinceId == null || _selectedProvinceId!.isEmpty) &&
        _selectedProvinceName.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn Tỉnh / Thành phố của kho hàng.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
      return;
    }
    if ((_selectedWardId == null || _selectedWardId!.isEmpty) &&
        _selectedWardName.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn Phường / Xã của kho hàng.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final payload = RegisterSellerPayload(
        sellerType: sellerType,
        legalName: _legalNameCtrl.text,
        taxCode: _taxCodeCtrl.text,
        businessLicenseMediaId: _businessLicenseMediaId,
        bankName: _bankNameCtrl.text,
        bankAccountNumber: _bankAccountNumberCtrl.text,
        bankAccountHolder: _bankAccountHolderCtrl.text,
        shopName: _shopNameCtrl.text,
        shopDescription: _shopDescriptionCtrl.text,
        shopPhone: _shopPhoneCtrl.text,
        contactName: _contactNameCtrl.text,
        provinceId: _selectedProvinceId,
        wardId: _selectedWardId,
        province: _selectedProvinceName,
        ward: _selectedWardName,
        detailAddress: _detailAddressCtrl.text,
      );

      final api = ref.read(sellerOnboardingApiProvider);
      if (isResubmit) {
        await api.resubmitApplication(payload);
      } else {
        await api.register(payload);
      }

      if (!mounted) {
        return;
      }
      _prefilledFromStatus = false;
      ref.invalidate(sellerApplicationStatusProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isResubmit
                ? 'Đã gửi lại hồ sơ mở gian hàng OCOP chờ xét duyệt.'
                : 'Đã nộp hồ sơ đăng ký gian hàng OCOP thành công.',
          ),
        ),
      );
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
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đăng ký gian hàng OCOP')),
        body: EmptyStateView(
          icon: Icons.storefront_outlined,
          title: 'Vui lòng đăng nhập',
          subtitle:
              'Đăng nhập tài khoản OCOP-Trust để nộp hồ sơ đăng ký bán hàng.',
          actionLabel: 'Đăng nhập ngay',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final statusAsync = ref.watch(sellerApplicationStatusProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      appBar: AppBar(
        title: const Text('Đăng ký gian hàng OCOP'),
        actions: [
          IconButton(
            tooltip: 'Làm mới trạng thái',
            onPressed: () {
              _prefilledFromStatus = false;
              ref.invalidate(sellerApplicationStatusProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: statusAsync.when(
        loading: () => const CardListSkeleton(itemCount: 4),
        error: (error, _) => ErrorStateView(
          message: error is ApiException
              ? error.message
              : 'Không thể tải trạng thái hồ sơ nhà bán hàng.',
          onRetry: () => ref.invalidate(sellerApplicationStatusProvider),
        ),
        data: (status) {
          if (status.isPending) {
            return _StatusSummaryView(
              status: status,
              icon: Icons.hourglass_top_rounded,
              accentBg: AppColors.brandGoldSoft,
              accentFg: AppColors.brandGoldDark,
              badgeLabel: 'Đang chờ xét duyệt',
              title: 'Hồ sơ gian hàng OCOP đang được thẩm định',
              subtitle:
                  'Ban quản trị OCOP-Trust sẽ đối chiếu thông tin pháp lý và phản hồi qua Thông báo ứng dụng.',
              onRefresh: () => ref.invalidate(sellerApplicationStatusProvider),
            );
          }

          if (status.isApproved) {
            return _StatusSummaryView(
              status: status,
              icon: Icons.verified_rounded,
              accentBg: AppColors.brandPrimarySoft,
              accentFg: AppColors.brandPrimary,
              badgeLabel: 'Đã duyệt',
              title: 'Gian hàng OCOP đã được kích hoạt',
              subtitle:
                  'Chúc mừng! Gian hàng của bạn đã sẵn sàng hoạt động trên hệ sinh thái OCOP-Trust.',
              onRefresh: () => ref.invalidate(sellerApplicationStatusProvider),
              primaryActionLabel: status.canAccessSellerChannel
                  ? 'Mở Kênh Người bán'
                  : null,
              onPrimaryAction: status.canAccessSellerChannel
                  ? () => context.push('/seller')
                  : null,
            );
          }

          if (status.isSuspended) {
            return _StatusSummaryView(
              status: status,
              icon: Icons.block_rounded,
              accentBg: AppColors.statusDangerSoft,
              accentFg: AppColors.statusDanger,
              badgeLabel: 'Tạm đình chỉ',
              title: 'Hồ sơ nhà bán hàng đang bị tạm đình chỉ',
              subtitle: status.reviewNote?.isNotEmpty == true
                  ? status.reviewNote!
                  : 'Vui lòng liên hệ bộ phận hỗ trợ OCOP-Trust để được giải đáp.',
              onRefresh: () => ref.invalidate(sellerApplicationStatusProvider),
            );
          }

          _prefillIfNeeded(status);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              children: [
                if (status.isRejected) ...[
                  SurfaceCard(
                    color: AppColors.statusDangerSoft,
                    borderColor: AppColors.statusDanger.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.statusDanger,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Hồ sơ trước đó cần bổ sung / chỉnh sửa',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.statusDanger,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if ((status.reviewNote ?? '').isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Lý do từ Admin: ${status.reviewNote}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ] else ...[
                  SurfaceCard(
                    color: AppColors.brandPrimarySoft,
                    borderColor:
                        AppColors.brandPrimary.withValues(alpha: 0.25),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.eco_rounded,
                          color: AppColors.brandPrimary,
                          size: 22,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mở gian hàng OCOP',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: AppColors.brandPrimaryDeep,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Kết nối nông sản chuẩn 3★–5★ tới người tiêu dùng toàn quốc với truy xuất nguồn gốc SHA-256 & quyết toán minh bạch.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Section 1: Legal profile & business license
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '1. Thông tin pháp lý chủ thể',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Loại hình kinh doanh *',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: SellerEntityType.values.map((type) {
                          final selected = _sellerType == type;
                          return ChoiceChip(
                            label: Text(type.labelVi),
                            selected: selected,
                            onSelected: (_) =>
                                setState(() => _sellerType = type),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _legalNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tên pháp lý *',
                          hintText: 'Nhập tên theo giấy tờ đăng ký',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().length < 2) {
                            return 'Vui lòng nhập tên pháp lý hợp lệ';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _taxCodeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Mã số thuế (không bắt buộc)',
                          hintText: 'VD: 0123456789',
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Ảnh giấy tờ đăng ký theo loại hình',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_businessLicensePreviewUrl != null &&
                          _businessLicensePreviewUrl!.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: CachedNetworkImage(
                            imageUrl: _businessLicensePreviewUrl!,
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => Container(
                              height: 90,
                              color: AppColors.surfaceMuted,
                              alignment: Alignment.center,
                              child: const Text(
                                'Đã đính kèm tài liệu giấy phép',
                                style:
                                    TextStyle(color: AppColors.textSecondary),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      OutlinedButton.icon(
                        onPressed:
                            _isUploadingLicense ? null : _pickAndUploadLicense,
                        icon: _isUploadingLicense
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(
                          _isUploadingLicense
                              ? 'Đang tải ảnh lên...'
                              : (_businessLicensePreviewUrl != null
                                  ? 'Thay đổi ảnh giấy phép'
                                  : 'Chọn ảnh giấy phép từ thư viện'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Section 2: Public shop & warehouse location
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '2. Thông tin gian hàng & Kho lấy hàng',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _shopNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tên gian hàng hiển thị *',
                          hintText: 'VD: Đặc sản OCOP Mộc Châu',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().length < 2) {
                            return 'Vui lòng nhập tên gian hàng';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _shopDescriptionCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Giới thiệu gian hàng',
                          hintText:
                              'Mô tả ngắn vùng nguyên liệu và sản phẩm chủ lực...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _contactNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Người đại diện liên hệ *',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Vui lòng nhập tên người đại diện';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _shopPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Số điện thoại hotline / lấy hàng *',
                          hintText: 'VD: 0912345678',
                        ),
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (trimmed.length < 9 || trimmed.length > 12) {
                            return 'Số điện thoại không hợp lệ';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      _LocationPickerTile(
                        label: 'Tỉnh / Thành phố *',
                        value: _selectedProvinceName.isEmpty
                            ? 'Chọn Tỉnh / Thành phố'
                            : _selectedProvinceName,
                        isPlaceholder: _selectedProvinceName.isEmpty,
                        onTap: _openProvincePicker,
                      ),
                      const SizedBox(height: 10),
                      _LocationPickerTile(
                        label: 'Phường / Xã *',
                        value: _selectedWardName.isEmpty
                            ? 'Chọn Phường / Xã'
                            : _selectedWardName,
                        isPlaceholder: _selectedWardName.isEmpty,
                        onTap: _openWardPicker,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _detailAddressCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Địa chỉ kho chi tiết *',
                          hintText: 'Số nhà, thôn/bản, đường...',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().length < 3) {
                            return 'Vui lòng nhập địa chỉ chi tiết';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Section 3: Settlement bank account
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '3. Tài khoản ngân hàng nhận quyết toán',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Sàn OCOP-Trust sẽ chuyển doanh thu bán hàng theo kỳ về tài khoản này.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _bankNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tên ngân hàng *',
                          hintText: 'VD: Vietcombank, Agribank, BIDV...',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Vui lòng nhập tên ngân hàng';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _bankAccountNumberCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Số tài khoản *',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().length < 6) {
                            return 'Số tài khoản phải có ít nhất 6 ký tự';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _bankAccountHolderCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Tên chủ tài khoản (VIẾT HOA KHÔNG DẤU) *',
                          hintText: 'Nhập tên theo thông tin ngân hàng',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().length < 2) {
                            return 'Vui lòng nhập tên chủ tài khoản';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () => _submitForm(isResubmit: status.isRejected),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _isSubmitting
                        ? 'Đang gửi hồ sơ...'
                        : (status.isRejected
                            ? 'Cập nhật & Gửi duyệt lại'
                            : 'Gửi hồ sơ mở gian hàng OCOP'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LocationPickerTile extends StatelessWidget {
  const _LocationPickerTile({
    required this.label,
    required this.value,
    required this.isPlaceholder,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool isPlaceholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
        child: Text(
          value,
          style: TextStyle(
            color: isPlaceholder
                ? AppColors.textSecondary
                : AppColors.textPrimary,
            fontSize: 14.5,
          ),
        ),
      ),
    );
  }
}

class _StatusSummaryView extends StatelessWidget {
  const _StatusSummaryView({
    required this.status,
    required this.icon,
    required this.accentBg,
    required this.accentFg,
    required this.badgeLabel,
    required this.title,
    required this.subtitle,
    required this.onRefresh,
    this.primaryActionLabel,
    this.onPrimaryAction,
  });

  final SellerApplicationStatusModel status;
  final IconData icon;
  final Color accentBg;
  final Color accentFg;
  final String badgeLabel;
  final String title;
  final String subtitle;
  final VoidCallback onRefresh;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final shop = status.shop;

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SurfaceCard(
            child: Column(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: accentBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: accentFg, size: 30),
                ),
                const SizedBox(height: 12),
                StatusPill(
                  label: badgeLabel,
                  backgroundColor: accentBg,
                  foregroundColor: accentFg,
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (primaryActionLabel != null && onPrimaryAction != null) ...[
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: onPrimaryAction,
                    icon: const Icon(Icons.storefront_rounded, size: 18),
                    label: Text(primaryActionLabel!),
                  ),
                ],
                if (status.isApproved && shop?.id.isNotEmpty == true)
                  TextButton(
                    onPressed: () => context.push('/shops/${shop!.id}'),
                    child: const Text('Xem gian hàng công khai'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chi tiết hồ sơ đã nộp',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _SummaryInfoRow(
                  label: 'Loại hình',
                  value: SellerEntityType.fromApi(status.sellerType)?.labelVi ??
                      'Chưa xác định',
                ),
                _SummaryInfoRow(
                  label: 'Tên pháp lý',
                  value: status.legalName ?? '—',
                ),
                if ((status.taxCode ?? '').isNotEmpty)
                  _SummaryInfoRow(
                    label: 'Mã số thuế',
                    value: status.taxCode!,
                  ),
                if (shop != null) ...[
                  _SummaryInfoRow(label: 'Tên gian hàng', value: shop.name),
                  _SummaryInfoRow(label: 'Hotline', value: shop.phone),
                  _SummaryInfoRow(
                    label: 'Kho lấy hàng',
                    value: shop.fullAddress.isNotEmpty ? shop.fullAddress : '—',
                  ),
                ],
                if ((status.bankName ?? '').isNotEmpty)
                  _SummaryInfoRow(
                    label: 'Ngân hàng',
                    value:
                        '${status.bankName} • ${AppFormatters.maskBankAccount(status.bankAccountNumber ?? '')}',
                  ),
                if (status.submittedAt != null)
                  _SummaryInfoRow(
                    label: 'Ngày nộp',
                    value: AppFormatters.formatDate(status.submittedAt!),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryInfoRow extends StatelessWidget {
  const _SummaryInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
