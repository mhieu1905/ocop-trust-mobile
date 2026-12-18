import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persisted local record of a scanned or manually verified OCOP QR code.
class ScanHistoryItem {
  const ScanHistoryItem({
    required this.hash,
    required this.isBatch,
    required this.scannedAt,
    this.title,
    this.subtitle,
    this.verified,
  });

  final String hash;
  final bool isBatch;
  final DateTime scannedAt;
  final String? title;
  final String? subtitle;
  final bool? verified;

  String get routePath =>
      isBatch ? '/traceability/batch/$hash' : '/traceability/$hash';

  String get shortHash =>
      hash.length > 16 ? '${hash.substring(0, 8)}…${hash.substring(hash.length - 8)}' : hash;

  ScanHistoryItem copyWith({
    String? title,
    String? subtitle,
    bool? verified,
    DateTime? scannedAt,
  }) {
    return ScanHistoryItem(
      hash: hash,
      isBatch: isBatch,
      scannedAt: scannedAt ?? this.scannedAt,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      verified: verified ?? this.verified,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'hash': hash,
      'isBatch': isBatch,
      'scannedAt': scannedAt.toIso8601String(),
      if (title != null) 'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (verified != null) 'verified': verified,
    };
  }

  factory ScanHistoryItem.fromJson(Map<String, dynamic> json) {
    return ScanHistoryItem(
      hash: (json['hash']?.toString() ?? '').toLowerCase(),
      isBatch: json['isBatch'] == true,
      scannedAt: DateTime.tryParse(json['scannedAt']?.toString() ?? '') ??
          DateTime.now(),
      title: json['title']?.toString(),
      subtitle: json['subtitle']?.toString(),
      verified: json['verified'] is bool ? json['verified'] as bool : null,
    );
  }
}

/// Persists up to 20 recent QR traceability verifications locally on device.
class ScanHistoryStorage {
  ScanHistoryStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _storageKey = 'ocop_qr_scan_history_v1';
  static const int maxItems = 20;

  final FlutterSecureStorage _storage;

  Future<List<ScanHistoryItem>> readAll() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.trim().isEmpty) {
        return const <ScanHistoryItem>[];
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <ScanHistoryItem>[];
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ScanHistoryItem.fromJson)
          .where((item) => item.hash.isNotEmpty)
          .toList();
    } catch (_) {
      return const <ScanHistoryItem>[];
    }
  }

  Future<List<ScanHistoryItem>> upsert(ScanHistoryItem item) async {
    final normalizedHash = item.hash.trim().toLowerCase();
    final existing = await readAll();
    final existingMatch = existing.cast<ScanHistoryItem?>().firstWhere(
          (e) =>
              e != null && e.hash == normalizedHash && e.isBatch == item.isBatch,
          orElse: () => null,
        );

    final merged = ScanHistoryItem(
      hash: normalizedHash,
      isBatch: item.isBatch,
      scannedAt: item.scannedAt,
      title: (item.title != null && item.title!.trim().isNotEmpty)
          ? item.title!.trim()
          : existingMatch?.title,
      subtitle: (item.subtitle != null && item.subtitle!.trim().isNotEmpty)
          ? item.subtitle!.trim()
          : existingMatch?.subtitle,
      verified: item.verified ?? existingMatch?.verified,
    );

    final updated = <ScanHistoryItem>[
      merged,
      ...existing.where(
        (e) => !(e.hash == normalizedHash && e.isBatch == item.isBatch),
      ),
    ];

    final capped = updated.length > maxItems
        ? updated.sublist(0, maxItems)
        : updated;

    await _saveAll(capped);
    return capped;
  }

  Future<List<ScanHistoryItem>> remove({
    required String hash,
    required bool isBatch,
  }) async {
    final normalizedHash = hash.trim().toLowerCase();
    final existing = await readAll();
    final updated = existing
        .where((e) => !(e.hash == normalizedHash && e.isBatch == isBatch))
        .toList();
    await _saveAll(updated);
    return updated;
  }

  Future<void> clear() async {
    await _storage.delete(key: _storageKey);
  }

  Future<void> _saveAll(List<ScanHistoryItem> items) async {
    final payload = jsonEncode(items.map((e) => e.toJson()).toList());
    await _storage.write(key: _storageKey, value: payload);
  }
}

final scanHistoryStorageProvider = Provider<ScanHistoryStorage>((ref) {
  return ScanHistoryStorage();
});

/// Riverpod notifier exposing and mutating local QR scan history.
class ScanHistoryController extends AsyncNotifier<List<ScanHistoryItem>> {
  @override
  Future<List<ScanHistoryItem>> build() async {
    return ref.watch(scanHistoryStorageProvider).readAll();
  }

  Future<void> recordScan({
    required String hash,
    required bool isBatch,
    String? title,
    String? subtitle,
    bool? verified,
  }) async {
    final storage = ref.read(scanHistoryStorageProvider);
    final updated = await storage.upsert(
      ScanHistoryItem(
        hash: hash,
        isBatch: isBatch,
        scannedAt: DateTime.now(),
        title: title,
        subtitle: subtitle,
        verified: verified,
      ),
    );
    state = AsyncValue.data(updated);
  }

  Future<void> removeItem(ScanHistoryItem item) async {
    final storage = ref.read(scanHistoryStorageProvider);
    final updated = await storage.remove(
      hash: item.hash,
      isBatch: item.isBatch,
    );
    state = AsyncValue.data(updated);
  }

  Future<void> clearAll() async {
    await ref.read(scanHistoryStorageProvider).clear();
    state = const AsyncValue.data(<ScanHistoryItem>[]);
  }
}

final scanHistoryControllerProvider =
    AsyncNotifierProvider<ScanHistoryController, List<ScanHistoryItem>>(
  ScanHistoryController.new,
);
