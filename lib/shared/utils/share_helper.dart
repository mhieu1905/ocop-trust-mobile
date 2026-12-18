import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme/app_colors.dart';

/// Builds canonical public OCOP-Trust share URLs and displays a reusable
/// share bottom sheet (copy link, copy message, or open in browser).
class ShareHelper {
  ShareHelper._();

  static const String _definedWebBaseUrl = String.fromEnvironment(
    'WEB_BASE_URL',
  );

  static const String _defaultWebBaseUrl = 'https://www.ocop-trust.online';

  static String get webBaseUrl {
    final raw = _definedWebBaseUrl.trim();
    if (raw.isEmpty) {
      return _defaultWebBaseUrl;
    }
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  static String productUrl(String productId) =>
      '$webBaseUrl/products/${productId.trim()}';

  static String shopUrl(String shopId) => '$webBaseUrl/shops/${shopId.trim()}';

  static String productTraceabilityUrl(String hash) =>
      '$webBaseUrl/traceability/verify/${hash.trim().toLowerCase()}';

  static String batchTraceabilityUrl(String hash) =>
      '$webBaseUrl/traceability/batch/${hash.trim().toLowerCase()}';

  static String buildShareMessage({
    required String title,
    required String url,
    String? subtitle,
  }) {
    final buffer = StringBuffer(title.trim());
    if (subtitle != null && subtitle.trim().isNotEmpty) {
      buffer.write('\n${subtitle.trim()}');
    }
    buffer.write('\n$url');
    return buffer.toString();
  }

  static Future<void> showShareLinkSheet(
    BuildContext context, {
    required String title,
    required String url,
    String? subtitle,
    String sheetHeading = 'Chia sẻ liên kết OCOP-Trust',
  }) async {
    final fullMessage = buildShareMessage(
      title: title,
      subtitle: subtitle,
      url: url,
    );

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.share_rounded,
                      color: AppColors.brandPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      sheetHeading,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCanvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      url,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.brandPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () async {
                  await HapticFeedback.selectionClick();
                  await Clipboard.setData(ClipboardData(text: url));
                  if (sheetContext.mounted) {
                    Navigator.of(sheetContext).pop();
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã sao chép liên kết chia sẻ.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.link_rounded, size: 18),
                label: const Text('Sao chép liên kết'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await HapticFeedback.selectionClick();
                        await Clipboard.setData(
                          ClipboardData(text: fullMessage),
                        );
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Đã sao chép tin nhắn kèm liên kết để gửi qua Zalo/Messenger.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_all_rounded, size: 18),
                      label: const Text('Sao chép tin nhắn'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri.tryParse(url);
                        if (uri != null &&
                            (uri.scheme == 'https' || uri.scheme == 'http')) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Mở trình duyệt'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
