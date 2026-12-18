import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/media/media_upload_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/security/biometric_guard_service.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/profile_api.dart';

/// Edit profile & refund bank account screen wired to `GET/PATCH /me`
/// and `MediaUploadService(purpose: MediaPurpose.avatar)`.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _bankAccountNumberController = TextEditingController();
  final _bankAccountNameController = TextEditingController();

  String? _avatarUrl;
  String? _uploadedAvatarMediaId;
  bool _isLoadingInitial = true;
  bool _isUploadingAvatar = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _bankNameController.dispose();
    _bankAccountNumberController.dispose();
    _bankAccountNameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ref.read(profileApiProvider).getProfile();
      if (!mounted) {
        return;
      }
      _fullNameController.text = profile.fullName;
      _phoneController.text = profile.phone ?? '';
      _bankNameController.text = profile.bankName ?? '';
      _bankAccountNumberController.text = profile.bankAccountNumber ?? '';
      _bankAccountNameController.text = profile.bankAccountName ?? '';
      setState(() {
        _avatarUrl = profile.avatarUrl;
        _isLoadingInitial = false;
      });
    } catch (_) {
      final fallbackUser = ref.read(authControllerProvider).user;
      if (!mounted) {
        return;
      }
      _fullNameController.text = fallbackUser?.fullName ?? '';
      _phoneController.text = fallbackUser?.phone ?? '';
      setState(() {
        _avatarUrl = fallbackUser?.avatarUrl;
        _isLoadingInitial = false;
      });
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) {
      return;
    }

    setState(() => _isUploadingAvatar = true);
    try {
      final uploaded = await ref
          .read(mediaUploadServiceProvider)
          .uploadPickedImage(file: picked, purpose: MediaPurpose.avatar);
      if (!mounted) {
        return;
      }
      setState(() {
        _uploadedAvatarMediaId = uploaded.id;
        _avatarUrl = uploaded.url;
        _isUploadingAvatar = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã tải ảnh đại diện. Bấm Lưu để cập nhật.'),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final hasBankFields = _bankNameController.text.trim().isNotEmpty ||
        _bankAccountNumberController.text.trim().isNotEmpty ||
        _bankAccountNameController.text.trim().isNotEmpty;
    if (hasBankFields) {
      final authResult = await ref
          .read(biometricGuardServiceProvider)
          .verifySensitiveActionIfEnabled(
            localizedReason:
                'Xác thực sinh trắc học để lưu thông tin ngân hàng hoàn tiền',
          );
      if (!authResult.success) {
        if (mounted && authResult.message != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(authResult.message!),
              backgroundColor: AppColors.statusDanger,
            ),
          );
        }
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(profileApiProvider).updateProfile(
            fullName: _fullNameController.text,
            phone: _phoneController.text,
            avatarMediaId: _uploadedAvatarMediaId,
            bankName: _bankNameController.text,
            bankAccountNumber: _bankAccountNumberController.text,
            bankAccountName: _bankAccountNameController.text,
          );
      await ref.read(authControllerProvider.notifier).restoreSession();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật hồ sơ thành công.')),
      );
      Navigator.of(context).pop();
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
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chỉnh sửa hồ sơ')),
      body: _isLoadingInitial
          ? const LoadingStateView(message: 'Đang tải thông tin hồ sơ...')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SurfaceCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Stack(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.brandPrimarySoft,
                                      width: 3,
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 46,
                                    backgroundColor: AppColors.brandPrimaryTint,
                                    backgroundImage: _avatarUrl != null &&
                                            _avatarUrl!.isNotEmpty
                                        ? CachedNetworkImageProvider(
                                            _avatarUrl!,
                                          )
                                        : null,
                                    child: _avatarUrl == null ||
                                            _avatarUrl!.isEmpty
                                        ? const Icon(
                                            Icons.person_rounded,
                                            size: 46,
                                            color: AppColors.brandPrimary,
                                          )
                                        : null,
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Material(
                                    color: AppColors.brandPrimary,
                                    shape: const CircleBorder(),
                                    elevation: 2,
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: _isUploadingAvatar
                                          ? null
                                          : _pickAndUploadAvatar,
                                      child: SizedBox(
                                        width: 36,
                                        height: 36,
                                        child: _isUploadingAvatar
                                            ? const Padding(
                                                padding: EdgeInsets.all(9),
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.camera_alt_rounded,
                                                size: 18,
                                                color: Colors.white,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _fullNameController,
                            decoration: const InputDecoration(
                              labelText: 'Họ và tên',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Vui lòng nhập họ và tên'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Số điện thoại',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SurfaceCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.account_balance_outlined,
                                size: 19,
                                color: AppColors.brandPrimary,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Tài khoản ngân hàng hoàn tiền (PayOS)',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _bankNameController,
                            decoration: const InputDecoration(
                              labelText: 'Tên ngân hàng',
                              hintText: 'VD: Vietcombank, MBBank...',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _bankAccountNumberController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Số tài khoản',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _bankAccountNameController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText:
                                  'Tên chủ tài khoản (viết hoa không dấu)',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    ElevatedButton(
                      onPressed:
                          (_isSaving || _isUploadingAvatar) ? null : _save,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Lưu thay đổi'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
