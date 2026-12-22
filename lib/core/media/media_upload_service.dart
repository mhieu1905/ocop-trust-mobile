import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';

/// Allowed media purposes matching backend `MediaPurpose` enum.
enum MediaPurpose {
  avatar('AVATAR'),
  review('REVIEW'),
  returnEvidence('RETURN_EVIDENCE'),
  chat('CHAT'),
  businessLicense('BUSINESS_LICENSE'),
  product('PRODUCT'),
  shopAsset('SHOP_ASSET'),
  ocopCertificate('OCOP_CERTIFICATE');

  const MediaPurpose(this.apiValue);

  final String apiValue;
}

/// Result returned after completing the 3-step presigned upload flow.
class UploadedMediaResult {
  const UploadedMediaResult({
    required this.id,
    required this.url,
  });

  final String id;
  final String url;
}

/// Handles 3-step direct-to-S3/MinIO uploads:
/// 1. `POST /media/presign`
/// 2. `PUT <uploadUrl>` (no Authorization header)
/// 3. `POST /media/:id/confirm`
class MediaUploadService {
  MediaUploadService(this._apiClient)
      : _uploadDio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 40),
          ),
        );

  static const int _maxImageBytes = 10 * 1024 * 1024; // 10 MB

  final ApiClient _apiClient;
  final Dio _uploadDio;

  String _resolveMimeType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  String _sanitizeFileName(String rawName) {
    final base = rawName.split(RegExp(r'[/\\]')).last;
    final cleaned = base.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (cleaned.isEmpty) {
      return 'upload.jpg';
    }
    return cleaned;
  }

  Future<UploadedMediaResult> uploadPickedImage({
    required XFile file,
    required MediaPurpose purpose,
  }) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const ApiException(message: 'Tệp hình ảnh trống.');
    }
    if (bytes.length > _maxImageBytes) {
      throw const ApiException(
        message: 'Dung lượng ảnh tối đa là 10MB. Vui lòng chọn ảnh nhỏ hơn.',
      );
    }

    final fileName = _sanitizeFileName(file.name);
    final mimeType = _resolveMimeType(fileName);

    final presignEnvelope = await _apiClient.post<Map<String, dynamic>>(
      '/media/presign',
      data: <String, dynamic>{
        'purpose': purpose.apiValue,
        'fileName': fileName,
        'mimeType': mimeType,
        'sizeBytes': bytes.length,
      },
      parser: (raw) => (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
    );

    final presign = presignEnvelope.data;
    final mediaId = presign['id']?.toString() ?? '';
    final uploadUrl = presign['uploadUrl']?.toString() ?? '';
    final publicUrl = presign['url']?.toString() ?? '';

    if (mediaId.isEmpty || uploadUrl.isEmpty) {
      throw const ApiException(
        message: 'Không nhận được đường dẫn tải ảnh hợp lệ từ máy chủ.',
      );
    }

    try {
      await _uploadDio.put<void>(
        uploadUrl,
        data: Stream<List<int>>.fromIterable(<List<int>>[bytes]),
        options: Options(
          headers: <String, dynamic>{
            HttpHeaders.contentTypeHeader: mimeType,
            HttpHeaders.contentLengthHeader: bytes.length,
          },
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }

    await _apiClient.post<Object?>(
      '/media/$mediaId/confirm',
      parser: (raw) => raw,
    );

    return UploadedMediaResult(id: mediaId, url: publicUrl);
  }
}

final mediaUploadServiceProvider = Provider<MediaUploadService>((ref) {
  return MediaUploadService(ref.watch(apiClientProvider));
});
