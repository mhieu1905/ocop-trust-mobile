/// Certificate metadata inside product and batch traceability verification payloads.
class TraceabilityCertificateInfo {
  const TraceabilityCertificateInfo({
    this.no,
    this.issuer,
    this.url,
    this.expiresAt,
    this.expired = false,
    this.hash,
    this.fileSha256,
  });

  final String? no;
  final String? issuer;
  final String? url;
  final String? expiresAt;
  final bool expired;
  final String? hash;
  final String? fileSha256;

  factory TraceabilityCertificateInfo.fromJson(Map<String, dynamic> json) {
    return TraceabilityCertificateInfo(
      no: json['no']?.toString(),
      issuer: json['issuer']?.toString(),
      url: json['url']?.toString(),
      expiresAt: json['expiresAt']?.toString(),
      expired: json['expired'] as bool? ?? false,
      hash: json['hash']?.toString(),
      fileSha256: json['fileSha256']?.toString(),
    );
  }
}

/// Anti-counterfeit QR scan telemetry inside verification payloads.
class TraceabilityScanStats {
  const TraceabilityScanStats({
    this.totalScans = 0,
    this.uniqueDevices24h = 0,
    this.firstScannedAt,
    this.lastScannedAt,
    this.anomalyWarning = false,
    this.anomalyReason,
  });

  final int totalScans;
  final int uniqueDevices24h;
  final DateTime? firstScannedAt;
  final DateTime? lastScannedAt;
  final bool anomalyWarning;
  final String? anomalyReason;

  factory TraceabilityScanStats.fromJson(Map<String, dynamic> json) {
    return TraceabilityScanStats(
      totalScans: (json['totalScans'] as num?)?.toInt() ?? 0,
      uniqueDevices24h: (json['uniqueDevices24h'] as num?)?.toInt() ?? 0,
      firstScannedAt: json['firstScannedAt'] != null
          ? DateTime.tryParse(json['firstScannedAt'].toString())
          : null,
      lastScannedAt: json['lastScannedAt'] != null
          ? DateTime.tryParse(json['lastScannedAt'].toString())
          : null,
      anomalyWarning: json['anomalyWarning'] as bool? ?? false,
      anomalyReason: json['anomalyReason']?.toString(),
    );
  }
}

/// Product snapshot returned inside `TraceabilityVerificationResult`.
class TraceabilityProductInfo {
  const TraceabilityProductInfo({
    required this.id,
    required this.name,
    required this.originProvince,
    required this.originLocation,
    required this.ocopStar,
    required this.manufactureDate,
    required this.shelfLifeMonths,
    required this.shopName,
    this.originStory,
    this.standard,
  });

  final String id;
  final String name;
  final String originProvince;
  final String originLocation;
  final String? originStory;
  final int ocopStar;
  final String? standard;
  final String manufactureDate;
  final int shelfLifeMonths;
  final String shopName;

  factory TraceabilityProductInfo.fromJson(Map<String, dynamic> json) {
    return TraceabilityProductInfo(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      originProvince: json['originProvince']?.toString() ?? '',
      originLocation: json['originLocation']?.toString() ?? '',
      originStory: json['originStory']?.toString(),
      ocopStar: (json['ocopStar'] as num?)?.toInt() ?? 3,
      standard: json['standard']?.toString(),
      manufactureDate: json['manufactureDate']?.toString() ?? '',
      shelfLifeMonths: (json['shelfLifeMonths'] as num?)?.toInt() ?? 0,
      shopName: json['shopName']?.toString() ?? '',
    );
  }
}

/// Full verification payload from `GET /traceability/verify/:hash`.
class TraceabilityVerificationResult {
  const TraceabilityVerificationResult({
    required this.verified,
    required this.offChainValid,
    required this.onChainStatus,
    required this.traceabilityHash,
    required this.certificate,
    required this.scanStats,
    required this.product,
    this.certificateHash,
    this.txHash,
    this.revokeTxHash,
    this.contractAddress,
    this.blockchainNetwork,
    this.blockNumber,
    this.explorerUrl,
    this.verifiedAt,
    this.onChainAnchoredAt,
    this.revokedAt,
    this.revokedReason,
  });

  final bool verified;
  final bool offChainValid;
  final String onChainStatus;
  final String traceabilityHash;
  final String? certificateHash;
  final String? txHash;
  final String? revokeTxHash;
  final String? contractAddress;
  final String? blockchainNetwork;
  final String? blockNumber;
  final String? explorerUrl;
  final DateTime? verifiedAt;
  final DateTime? onChainAnchoredAt;
  final DateTime? revokedAt;
  final String? revokedReason;
  final TraceabilityCertificateInfo certificate;
  final TraceabilityScanStats scanStats;
  final TraceabilityProductInfo product;

  factory TraceabilityVerificationResult.fromJson(Map<String, dynamic> json) {
    return TraceabilityVerificationResult(
      verified: json['verified'] as bool? ?? false,
      offChainValid: json['offChainValid'] as bool? ?? false,
      onChainStatus: json['onChainStatus']?.toString() ?? 'NONE',
      traceabilityHash: json['traceabilityHash']?.toString() ?? '',
      certificateHash: json['certificateHash']?.toString(),
      txHash: json['txHash']?.toString(),
      revokeTxHash: json['revokeTxHash']?.toString(),
      contractAddress: json['contractAddress']?.toString(),
      blockchainNetwork: json['blockchainNetwork']?.toString(),
      blockNumber: json['blockNumber']?.toString(),
      explorerUrl: json['explorerUrl']?.toString(),
      verifiedAt: json['verifiedAt'] != null
          ? DateTime.tryParse(json['verifiedAt'].toString())
          : null,
      onChainAnchoredAt: json['onChainAnchoredAt'] != null
          ? DateTime.tryParse(json['onChainAnchoredAt'].toString())
          : null,
      revokedAt: json['revokedAt'] != null
          ? DateTime.tryParse(json['revokedAt'].toString())
          : null,
      revokedReason: json['revokedReason']?.toString(),
      certificate: TraceabilityCertificateInfo.fromJson(
        (json['certificate'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
      scanStats: TraceabilityScanStats.fromJson(
        (json['scanStats'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
      product: TraceabilityProductInfo.fromJson(
        (json['product'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
  }
}

/// Supply-chain milestone inside `ProductBatch.timelineEvents`.
class BatchTimelineEventModel {
  const BatchTimelineEventModel({
    required this.stage,
    required this.title,
    required this.occurredAt,
    this.location,
    this.note,
  });

  final String stage;
  final String title;
  final String occurredAt;
  final String? location;
  final String? note;

  String get stageLabel {
    switch (stage.toUpperCase()) {
      case 'HARVESTED':
        return 'Thu hoạch';
      case 'PROCESSED':
        return 'Sơ chế & Chế biến';
      case 'QUALITY_TESTED':
        return 'Kiểm định chất lượng';
      case 'PACKAGED':
        return 'Đóng gói & Dán tem';
      case 'SHIPPED':
        return 'Xuất kho phân phối';
      default:
        return stage;
    }
  }

  factory BatchTimelineEventModel.fromJson(Map<String, dynamic> json) {
    return BatchTimelineEventModel(
      stage: json['stage']?.toString() ?? 'HARVESTED',
      title: json['title']?.toString() ?? '',
      occurredAt: json['occurredAt']?.toString() ?? '',
      location: json['location']?.toString(),
      note: json['note']?.toString(),
    );
  }
}

/// Production batch metadata inside `BatchVerificationResultModel`.
class BatchDetailInfoModel {
  const BatchDetailInfoModel({
    required this.id,
    required this.batchCode,
    required this.manufactureDate,
    required this.quantity,
    required this.unit,
    this.expiryDate,
    this.expired = false,
    this.harvestLocation,
    this.notes,
    this.qrCodeUrl,
    this.timelineEvents = const <BatchTimelineEventModel>[],
  });

  final String id;
  final String batchCode;
  final String manufactureDate;
  final String? expiryDate;
  final bool expired;
  final int quantity;
  final String unit;
  final String? harvestLocation;
  final String? notes;
  final String? qrCodeUrl;
  final List<BatchTimelineEventModel> timelineEvents;

  factory BatchDetailInfoModel.fromJson(Map<String, dynamic> json) {
    final rawEvents = json['timelineEvents'];
    return BatchDetailInfoModel(
      id: json['id']?.toString() ?? '',
      batchCode: json['batchCode']?.toString() ?? '',
      manufactureDate: json['manufactureDate']?.toString() ?? '',
      expiryDate: json['expiryDate']?.toString(),
      expired: json['expired'] as bool? ?? false,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unit: json['unit']?.toString() ?? 'sản phẩm',
      harvestLocation: json['harvestLocation']?.toString(),
      notes: json['notes']?.toString(),
      qrCodeUrl: json['qrCodeUrl']?.toString(),
      timelineEvents: rawEvents is List
          ? rawEvents
              .whereType<Map<String, dynamic>>()
              .map(BatchTimelineEventModel.fromJson)
              .toList()
          : const <BatchTimelineEventModel>[],
    );
  }
}

/// Parent OCOP product info embedded inside `BatchVerificationResultModel`.
class BatchProductInfoModel {
  const BatchProductInfoModel({
    required this.id,
    required this.name,
    required this.originProvince,
    required this.originLocation,
    required this.ocopStar,
    required this.shopName,
    this.standard,
    this.traceabilityHash,
  });

  final String id;
  final String name;
  final String originProvince;
  final String originLocation;
  final int ocopStar;
  final String? standard;
  final String shopName;
  final String? traceabilityHash;

  factory BatchProductInfoModel.fromJson(Map<String, dynamic> json) {
    return BatchProductInfoModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      originProvince: json['originProvince']?.toString() ?? '',
      originLocation: json['originLocation']?.toString() ?? '',
      ocopStar: (json['ocopStar'] as num?)?.toInt() ?? 3,
      standard: json['standard']?.toString(),
      shopName: json['shopName']?.toString() ?? '',
      traceabilityHash: json['traceabilityHash']?.toString(),
    );
  }
}

/// Full batch verification payload from `GET /traceability/batches/verify/:hash`.
class BatchVerificationResultModel {
  const BatchVerificationResultModel({
    required this.verified,
    required this.offChainValid,
    required this.onChainStatus,
    required this.batchHash,
    required this.batch,
    required this.product,
    required this.certificate,
    required this.scanStats,
    this.txHash,
    this.revokeTxHash,
    this.contractAddress,
    this.blockNumber,
    this.blockchainNetwork,
    this.explorerUrl,
    this.onChainAnchoredAt,
    this.revokedAt,
    this.revokedReason,
  });

  final bool verified;
  final bool offChainValid;
  final String onChainStatus;
  final String batchHash;
  final String? txHash;
  final String? revokeTxHash;
  final String? contractAddress;
  final String? blockNumber;
  final String? blockchainNetwork;
  final String? explorerUrl;
  final DateTime? onChainAnchoredAt;
  final DateTime? revokedAt;
  final String? revokedReason;
  final BatchDetailInfoModel batch;
  final BatchProductInfoModel product;
  final TraceabilityCertificateInfo certificate;
  final TraceabilityScanStats scanStats;

  factory BatchVerificationResultModel.fromJson(Map<String, dynamic> json) {
    return BatchVerificationResultModel(
      verified: json['verified'] as bool? ?? false,
      offChainValid: json['offChainValid'] as bool? ?? false,
      onChainStatus: json['onChainStatus']?.toString() ?? 'NONE',
      batchHash: json['batchHash']?.toString() ?? '',
      txHash: json['txHash']?.toString(),
      revokeTxHash: json['revokeTxHash']?.toString(),
      contractAddress: json['contractAddress']?.toString(),
      blockNumber: json['blockNumber']?.toString(),
      blockchainNetwork: json['blockchainNetwork']?.toString(),
      explorerUrl: json['explorerUrl']?.toString(),
      onChainAnchoredAt: json['onChainAnchoredAt'] != null
          ? DateTime.tryParse(json['onChainAnchoredAt'].toString())
          : null,
      revokedAt: json['revokedAt'] != null
          ? DateTime.tryParse(json['revokedAt'].toString())
          : null,
      revokedReason: json['revokedReason']?.toString(),
      batch: BatchDetailInfoModel.fromJson(
        (json['batch'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
      product: BatchProductInfoModel.fromJson(
        (json['product'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
      certificate: TraceabilityCertificateInfo.fromJson(
        (json['certificate'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
      scanStats: TraceabilityScanStats.fromJson(
        (json['scanStats'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
  }
}
