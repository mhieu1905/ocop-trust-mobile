import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/utils/share_helper.dart';
import '../../../shared/widgets/ocop_star_badge.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../data/scan_history_storage.dart';
import '../data/traceability_api.dart';

/// SHA-256 & Blockchain v2 product origin verification result screen
/// connected to `GET /traceability/verify/:hash`.
class TraceabilityResultScreen extends ConsumerWidget {
  const TraceabilityResultScreen({super.key, required this.hash});

  final String hash;

  Future<void> _openExternalUrl(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể mở liên kết trình duyệt.')),
      );
    }
  }

  Future<void> _copyHash(
    BuildContext context,
    String label,
    String value,
  ) async {
    await HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã sao chép $label')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verificationAsync = ref.watch(traceabilityVerificationProvider(hash));

    ref.listen(traceabilityVerificationProvider(hash), (_, next) {
      next.whenData((result) {
        final isRevoked =
            result.onChainStatus == 'REVOKED' || result.revokedAt != null;
        final isValid = result.verified && !isRevoked && !result.certificate.expired;
        ref.read(scanHistoryControllerProvider.notifier).recordScan(
              hash: hash,
              isBatch: false,
              title: result.product.name,
              subtitle: result.product.originProvince,
              verified: isValid,
            );
      });
    });

    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      body: verificationAsync.when(
        loading: () => Scaffold(
          appBar: AppBar(title: const Text('Kết quả truy xuất nguồn gốc')),
          body: const LoadingStateView(
            message: 'Đang đối chiếu mã băm SHA-256 & Smart Contract...',
          ),
        ),
        error: (error, _) => Scaffold(
          appBar: AppBar(title: const Text('Kết quả truy xuất nguồn gốc')),
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ErrorStateView(
                  message: error is ApiException
                      ? error.message
                      : 'Không tìm thấy hồ sơ sản phẩm cho mã băm này.',
                  onRetry: () =>
                      ref.invalidate(traceabilityVerificationProvider(hash)),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.pushReplacement('/traceability/batch/$hash'),
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: const Text('Thử kiểm tra theo Lô sản xuất'),
                ),
              ],
            ),
          ),
        ),
        data: (result) {
          final isRevoked =
              result.onChainStatus == 'REVOKED' || result.revokedAt != null;
          final isCertExpired = result.certificate.expired;
          final isValid = result.verified && !isRevoked && !isCertExpired;

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Container(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        MediaQuery.of(context).padding.top + 8,
                        16,
                        68,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isValid
                              ? const [
                                  AppColors.brandPrimaryDeep,
                                  AppColors.brandPrimary,
                                ]
                              : const [
                                  Color(0xFF991B1B),
                                  AppColors.statusDanger,
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(28),
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Quay lại',
                            onPressed: () => context.pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'Chứng thư nguồn gốc OCOP',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Chia sẻ chứng thư',
                            onPressed: () => ShareHelper.showShareLinkSheet(
                              context,
                              title:
                                  'Chứng thư OCOP: ${result.product.name}',
                              subtitle:
                                  'Xuất xứ ${result.product.originProvince} • OCOP ${result.product.ocopStar}★',
                              url: ShareHelper.productTraceabilityUrl(hash),
                              sheetHeading: 'Chia sẻ chứng thư nguồn gốc',
                            ),
                            icon: const Icon(
                              Icons.share_outlined,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -46),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            SurfaceCard(
                              borderRadius: 22,
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                children: [
                                  Container(
                                    width: 74,
                                    height: 74,
                                    decoration: BoxDecoration(
                                      color: isValid
                                          ? AppColors.brandPrimarySoft
                                          : AppColors.statusDangerSoft,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Container(
                                        width: 56,
                                        height: 56,
                                        decoration: BoxDecoration(
                                          color: isValid
                                              ? AppColors.brandPrimary
                                              : AppColors.statusDanger,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isValid
                                              ? Icons.verified_user_rounded
                                              : Icons.gpp_bad_rounded,
                                          color: Colors.white,
                                          size: 28,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    isValid
                                        ? 'Xác thực nguồn gốc OCOP hợp lệ'
                                        : isRevoked
                                            ? 'Chứng nhận đã bị thu hồi'
                                            : isCertExpired
                                                ? 'Chứng nhận OCOP đã hết hiệu lực'
                                                : 'Cảnh báo: Dữ liệu không khớp SHA-256',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isValid
                                        ? 'Khớp 2 lớp: Cơ sở dữ liệu SHA-256 & Smart Contract OcopRegistry v2'
                                        : result.revokedReason ??
                                            'Không thể xác minh tính nguyên bản hoặc chứng nhận đã hết hạn.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      StatusPill(
                                        label:
                                            'On-chain: ${result.onChainStatus}',
                                        backgroundColor: isValid
                                            ? AppColors.brandPrimarySoft
                                            : AppColors.statusDangerSoft,
                                        foregroundColor: isValid
                                            ? AppColors.brandPrimaryDark
                                            : AppColors.statusDanger,
                                        icon: Icons.link_rounded,
                                      ),
                                      StatusPill(
                                        label:
                                            '${result.scanStats.totalScans} lượt quét',
                                        backgroundColor: AppColors.surfaceCanvas,
                                        foregroundColor: AppColors.textPrimary,
                                        borderColor: AppColors.borderSubtle,
                                        icon: Icons.qr_code_scanner_rounded,
                                      ),
                                      if (result.blockchainNetwork != null &&
                                          result.blockchainNetwork!.isNotEmpty)
                                        StatusPill(
                                          label: result.blockchainNetwork!,
                                          backgroundColor:
                                              AppColors.statusInfoSoft,
                                          foregroundColor: AppColors.statusInfo,
                                          icon: Icons.hub_outlined,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (result.scanStats.anomalyWarning) ...[
                              const SizedBox(height: 12),
                              SurfaceCard(
                                color: AppColors.brandGoldTint,
                                borderColor: AppColors.brandGoldSoft,
                                elevated: false,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      color: AppColors.brandGoldDark,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        result.scanStats.anomalyReason ??
                                            'Phát hiện tần suất quét bất thường từ nhiều thiết bị trong 24 giờ qua. Hãy kiểm tra kỹ bao bì gốc.',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.brandGoldDark,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            SurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  OcopStarBadge(stars: result.product.ocopStar),
                                  const SizedBox(height: 10),
                                  Text(
                                    result.product.name,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.storefront_rounded,
                                        size: 16,
                                        color: AppColors.brandPrimary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          result.product.shopName,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  _SpecGrid(
                                    items: <(String, String)>[
                                      (
                                        'Xuất xứ',
                                        result.product.originProvince,
                                      ),
                                      (
                                        'Tiêu chuẩn',
                                        result.product.standard ?? 'OCOP Chuẩn',
                                      ),
                                      (
                                        'Ngày SX',
                                        result.product.manufactureDate,
                                      ),
                                      (
                                        'Hạn dùng',
                                        '${result.product.shelfLifeMonths} tháng',
                                      ),
                                      if (result.certificate.no != null &&
                                          result.certificate.no!.isNotEmpty)
                                        ('Số CN OCOP', result.certificate.no!),
                                      if (result.certificate.issuer != null &&
                                          result.certificate.issuer!.isNotEmpty)
                                        (
                                          'Cơ quan cấp',
                                          result.certificate.issuer!,
                                        ),
                                      if (result.certificate.expiresAt !=
                                              null &&
                                          result
                                              .certificate.expiresAt!.isNotEmpty)
                                        (
                                          'Hiệu lực CN',
                                          result.certificate.expiresAt!,
                                        ),
                                      if (result.verifiedAt != null)
                                        (
                                          'Ngày duyệt',
                                          AppFormatters.formatDate(
                                            result.verifiedAt!,
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (result.certificate.url != null &&
                                      result.certificate.url!.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: () => _openExternalUrl(
                                        context,
                                        result.certificate.url!,
                                      ),
                                      icon: const Icon(
                                        Icons.assignment_turned_in_outlined,
                                        size: 17,
                                      ),
                                      label: const Text(
                                        'Xem bản scan Giấy chứng nhận OCOP',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.shield_outlined,
                                        color: AppColors.brandPrimary,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Giám sát quét tem chống làm giả',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _SpecGrid(
                                    items: <(String, String)>[
                                      (
                                        'Tổng lượt quét',
                                        '${result.scanStats.totalScans} lần',
                                      ),
                                      (
                                        'Thiết bị 24h qua',
                                        '${result.scanStats.uniqueDevices24h} thiết bị',
                                      ),
                                      if (result.scanStats.firstScannedAt !=
                                          null)
                                        (
                                          'Quét lần đầu',
                                          AppFormatters.formatDateTime(
                                            result.scanStats.firstScannedAt!,
                                          ),
                                        ),
                                      if (result.scanStats.lastScannedAt !=
                                          null)
                                        (
                                          'Quét gần nhất',
                                          AppFormatters.formatDateTime(
                                            result.scanStats.lastScannedAt!,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.fingerprint_rounded,
                                        color: AppColors.brandPrimary,
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Chứng cứ mật mã học SHA-256 & On-chain',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _HashCodeBlock(
                                    label: 'Traceability Hash (SHA-256)',
                                    value: result.traceabilityHash,
                                    onCopy: () => _copyHash(
                                      context,
                                      'Traceability Hash',
                                      result.traceabilityHash,
                                    ),
                                  ),
                                  if (result.certificate.fileSha256 != null &&
                                      result.certificate.fileSha256!
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    _HashCodeBlock(
                                      label:
                                          'SHA-256 File Chứng nhận gốc (Binary)',
                                      value: result.certificate.fileSha256!,
                                      onCopy: () => _copyHash(
                                        context,
                                        'File SHA-256',
                                        result.certificate.fileSha256!,
                                      ),
                                    ),
                                  ],
                                  if (result.txHash != null &&
                                      result.txHash!.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    _HashCodeBlock(
                                      label: 'Transaction Hash (On-chain)',
                                      value: result.txHash!,
                                      onCopy: () => _copyHash(
                                        context,
                                        'Transaction Hash',
                                        result.txHash!,
                                      ),
                                    ),
                                  ],
                                  if (result.explorerUrl != null &&
                                      result.explorerUrl!.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    OutlinedButton.icon(
                                      onPressed: () => _openExternalUrl(
                                        context,
                                        result.explorerUrl!,
                                      ),
                                      icon: const Icon(
                                        Icons.open_in_new_rounded,
                                        size: 17,
                                      ),
                                      label: const Text(
                                        'Xem giao dịch trên Blockchain Explorer',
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
                  ],
                ),
              ),
              if (result.product.id.isNotEmpty)
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    border: const Border(
                      top: BorderSide(color: AppColors.borderSubtle),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadowMedium,
                        blurRadius: 18,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            context.push('/products/${result.product.id}'),
                        icon: const Icon(Icons.shopping_bag_outlined, size: 20),
                        label: const Text('Xem chi tiết & Đặt mua sản phẩm'),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SpecGrid extends StatelessWidget {
  const _SpecGrid({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: items.map((pair) {
            return SizedBox(
              width: tileWidth,
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCanvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pair.$1,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      pair.$2,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _HashCodeBlock extends StatelessWidget {
  const _HashCodeBlock({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onCopy,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  children: [
                    Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: AppColors.brandPrimary,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Sao chép',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(
            value,
            style: GoogleFonts.robotoMono(
              fontSize: 11.5,
              color: const Color(0xFFE2E8F0),
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
