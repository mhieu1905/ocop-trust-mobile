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
import '../data/traceability_models.dart';

/// Production batch verification screen wired to
/// `GET /traceability/batches/verify/:hash`, showing the 5-stage agricultural
/// supply-chain timeline, anti-counterfeit scan telemetry, and on-chain proofs.
class BatchTraceabilityResultScreen extends ConsumerWidget {
  const BatchTraceabilityResultScreen({super.key, required this.hash});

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

  IconData _stageIcon(String stage) {
    switch (stage.toUpperCase()) {
      case 'HARVESTED':
        return Icons.agriculture_rounded;
      case 'PROCESSED':
        return Icons.precision_manufacturing_outlined;
      case 'QUALITY_TESTED':
        return Icons.science_outlined;
      case 'PACKAGED':
        return Icons.inventory_2_outlined;
      case 'SHIPPED':
        return Icons.local_shipping_outlined;
      default:
        return Icons.check_circle_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batchAsync = ref.watch(batchTraceabilityVerificationProvider(hash));

    ref.listen(batchTraceabilityVerificationProvider(hash), (_, next) {
      next.whenData((result) {
        final isRevoked =
            result.onChainStatus == 'REVOKED' || result.revokedAt != null;
        final isValid = result.verified && !isRevoked && !result.batch.expired;
        ref.read(scanHistoryControllerProvider.notifier).recordScan(
              hash: hash,
              isBatch: true,
              title: 'Lô ${result.batch.batchCode} • ${result.product.name}',
              subtitle: result.product.originProvince,
              verified: isValid,
            );
      });
    });

    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      body: batchAsync.when(
        loading: () => Scaffold(
          appBar: AppBar(title: const Text('Truy xuất lô sản xuất')),
          body: const LoadingStateView(
            message: 'Đang xác thực mã băm lô sản xuất & hành trình nông sản...',
          ),
        ),
        error: (error, _) => Scaffold(
          appBar: AppBar(title: const Text('Truy xuất lô sản xuất')),
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ErrorStateView(
                  message: error is ApiException
                      ? error.message
                      : 'Không tìm thấy dữ liệu lô sản xuất cho mã băm này.',
                  onRetry: () => ref.invalidate(
                    batchTraceabilityVerificationProvider(hash),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.pushReplacement('/traceability/$hash'),
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: const Text('Thử kiểm tra theo Hồ sơ sản phẩm'),
                ),
              ],
            ),
          ),
        ),
        data: (result) {
          final isRevoked =
              result.onChainStatus == 'REVOKED' || result.revokedAt != null;
          final isBatchExpired = result.batch.expired;
          final isValid = result.verified && !isRevoked && !isBatchExpired;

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
                            onPressed: () => context.pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Lô sản xuất ${result.batch.batchCode}',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Chia sẻ truy xuất lô',
                            onPressed: () => ShareHelper.showShareLinkSheet(
                              context,
                              title:
                                  'Lô ${result.batch.batchCode} • ${result.product.name}',
                              subtitle:
                                  'Truy xuất hành trình nông sản OCOP ${result.product.ocopStar}★',
                              url: ShareHelper.batchTraceabilityUrl(hash),
                              sheetHeading: 'Chia sẻ chứng thư lô sản xuất',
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
                            // Verification status card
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
                                    isRevoked
                                        ? 'CẢNH BÁO: Lô sản xuất đã bị thu hồi!'
                                        : isBatchExpired
                                            ? 'Lô sản phẩm đã quá hạn sử dụng'
                                            : isValid
                                                ? 'Lô sản xuất OCOP chính gốc'
                                                : 'Cảnh báo: Mã băm lô không hợp lệ',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                      color: isRevoked
                                          ? AppColors.statusDanger
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isRevoked
                                        ? (result.revokedReason ??
                                            'Hợp tác xã đã phát lệnh thu hồi lô hàng này trên Blockchain. Vui lòng ngừng sử dụng và liên hệ gian hàng.')
                                        : isValid
                                            ? 'Đã xác minh nguyên vẹn SHA-256 & Smart Contract OcopRegistry v2'
                                            : 'Dữ liệu lô hàng không khớp hoặc chứng nhận OCOP đã hết hiệu lực.',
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
                                            'Mã lô: ${result.batch.batchCode}',
                                        backgroundColor:
                                            AppColors.brandGoldSoft,
                                        foregroundColor:
                                            AppColors.brandGoldDark,
                                        icon: Icons.qr_code_2_rounded,
                                      ),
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
                                            'Cảnh báo chống giả: Tem QR lô hàng này được quét từ bất thường nhiều thiết bị trong 24h qua.',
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
                            // Batch metadata & parent product card
                            SurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      OcopStarBadge(
                                        stars: result.product.ocopStar,
                                      ),
                                      const SizedBox(width: 8),
                                      if (result.batch.expired)
                                        const StatusPill(
                                          label: 'Quá hạn SD',
                                          backgroundColor:
                                              AppColors.statusDangerSoft,
                                          foregroundColor:
                                              AppColors.statusDanger,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    result.product.name,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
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
                                  _BatchInfoGrid(
                                    items: <(String, String)>[
                                      ('Mã lô SX', result.batch.batchCode),
                                      (
                                        'Sản lượng lô',
                                        '${result.batch.quantity} ${result.batch.unit}',
                                      ),
                                      (
                                        'Ngày sản xuất',
                                        result.batch.manufactureDate,
                                      ),
                                      if (result.batch.expiryDate != null &&
                                          result.batch.expiryDate!.isNotEmpty)
                                        (
                                          'Hạn sử dụng',
                                          result.batch.expiryDate!,
                                        ),
                                      (
                                        'Vùng nguyên liệu',
                                        result.batch.harvestLocation
                                                    ?.isNotEmpty ==
                                                true
                                            ? result.batch.harvestLocation!
                                            : result.product.originProvince,
                                      ),
                                      if (result.certificate.no != null &&
                                          result.certificate.no!.isNotEmpty)
                                        ('Số CN OCOP', result.certificate.no!),
                                    ],
                                  ),
                                  if (result.batch.notes != null &&
                                      result.batch.notes!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: AppColors.brandPrimaryTint,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Ghi chú lô: ${result.batch.notes}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.brandPrimaryDeep,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (result.product.traceabilityHash != null &&
                                      result.product.traceabilityHash!
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: () => context.push(
                                        '/traceability/${result.product.traceabilityHash}',
                                      ),
                                      icon: const Icon(
                                        Icons.workspace_premium_outlined,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Xem hồ sơ chứng nhận gốc của sản phẩm',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            // 5-stage Agricultural Supply-Chain Timeline
                            SurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.timeline_rounded,
                                        color: AppColors.brandPrimary,
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Hành trình nông sản (Từ nông trại tới bàn ăn)',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  if (result.batch.timelineEvents.isEmpty)
                                    const Text(
                                      'Lô sản xuất này chưa ghi nhận chi tiết từng mốc công đoạn.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    )
                                  else
                                    ...List.generate(
                                      result.batch.timelineEvents.length,
                                      (index) {
                                        final event =
                                            result.batch.timelineEvents[index];
                                        final isLast = index ==
                                            result.batch.timelineEvents.length -
                                                1;
                                        return _TimelineStepTile(
                                          event: event,
                                          icon: _stageIcon(event.stage),
                                          isLast: isLast,
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            // Cryptographic & Blockchain Proofs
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
                                          'Bằng chứng niêm phong Blockchain v2',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _BatchHashBlock(
                                    label: 'Batch Hash (SHA-256)',
                                    value: result.batchHash,
                                    onCopy: () => _copyHash(
                                      context,
                                      'Batch Hash',
                                      result.batchHash,
                                    ),
                                  ),
                                  if (result.certificate.fileSha256 != null &&
                                      result.certificate.fileSha256!
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    _BatchHashBlock(
                                      label:
                                          'SHA-256 File Chứng nhận OCOP gốc',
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
                                    _BatchHashBlock(
                                      label: 'Anchor Transaction Hash',
                                      value: result.txHash!,
                                      onCopy: () => _copyHash(
                                        context,
                                        'Transaction Hash',
                                        result.txHash!,
                                      ),
                                    ),
                                  ],
                                  if (result.revokeTxHash != null &&
                                      result.revokeTxHash!.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    _BatchHashBlock(
                                      label: 'Revoke Transaction Hash',
                                      value: result.revokeTxHash!,
                                      onCopy: () => _copyHash(
                                        context,
                                        'Revoke Transaction Hash',
                                        result.revokeTxHash!,
                                      ),
                                    ),
                                  ],
                                  if (result.onChainAnchoredAt != null) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      'Thời điểm neo chuỗi: ${AppFormatters.formatDateTime(result.onChainAnchoredAt!)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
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
                                        'Kiểm chứng trên Blockchain Explorer',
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

class _TimelineStepTile extends StatelessWidget {
  const _TimelineStepTile({
    required this.event,
    required this.icon,
    required this.isLast,
  });

  final BatchTimelineEventModel event;
  final IconData icon;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.brandPrimarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 17, color: AppColors.brandPrimaryDark),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: AppColors.brandPrimary.withValues(alpha: 0.25),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCanvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StatusPill(
                          label: event.stageLabel,
                          backgroundColor: AppColors.brandPrimaryTint,
                          foregroundColor: AppColors.brandPrimaryDark,
                        ),
                        const Spacer(),
                        Text(
                          event.occurredAt,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      event.title.isNotEmpty ? event.title : event.stageLabel,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (event.location != null &&
                        event.location!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.place_outlined,
                            size: 13.5,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              event.location!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (event.note != null &&
                        event.note!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        event.note!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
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

class _BatchInfoGrid extends StatelessWidget {
  const _BatchInfoGrid({required this.items});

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

class _BatchHashBlock extends StatelessWidget {
  const _BatchHashBlock({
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
