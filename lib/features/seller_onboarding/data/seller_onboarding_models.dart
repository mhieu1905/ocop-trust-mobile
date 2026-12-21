/// Seller entity types matching backend `SellerType` enum.
enum SellerEntityType {
  individual('individual', 'Cá nhân'),
  household('household', 'Hộ kinh doanh'),
  cooperative('cooperative', 'Hợp tác xã'),
  enterprise('enterprise', 'Doanh nghiệp');

  const SellerEntityType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static SellerEntityType? fromApi(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    for (final value in SellerEntityType.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return null;
  }
}

/// Shop summary returned inside `GET /seller/status`.
class SellerShopSummaryModel {
  const SellerShopSummaryModel({
    required this.id,
    required this.name,
    this.description,
    this.phone = '',
    this.contactName = '',
    this.provinceId,
    this.wardId,
    this.province = '',
    this.district = '',
    this.ward = '',
    this.detailAddress = '',
    this.status = '',
    this.createdAt,
  });

  final String id;
  final String name;
  final String? description;
  final String phone;
  final String contactName;
  final String? provinceId;
  final String? wardId;
  final String province;
  final String district;
  final String ward;
  final String detailAddress;
  final String status;
  final DateTime? createdAt;

  String get fullAddress {
    final parts = <String>[
      detailAddress.trim(),
      ward.trim(),
      if (district.trim().isNotEmpty) district.trim(),
      province.trim(),
    ].where((p) => p.isNotEmpty).toList();
    return parts.join(', ');
  }

  factory SellerShopSummaryModel.fromJson(Map<String, dynamic> json) {
    return SellerShopSummaryModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      phone: json['phone']?.toString() ?? '',
      contactName: json['contactName']?.toString() ?? '',
      provinceId: json['provinceId']?.toString(),
      wardId: json['wardId']?.toString(),
      province: json['province']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      ward: json['ward']?.toString() ?? '',
      detailAddress: json['detailAddress']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

/// Seller onboarding application status returned by `GET /seller/status`,
/// `POST /seller/register`, and `PUT /seller/application`.
class SellerApplicationStatusModel {
  const SellerApplicationStatusModel({
    required this.hasProfile,
    this.id,
    this.sellerType,
    this.legalName,
    this.taxCode,
    this.businessLicenseUrl,
    this.bankName,
    this.bankAccountNumber,
    this.bankAccountHolder,
    this.status,
    this.reviewNote,
    this.submittedAt,
    this.shop,
  });

  final bool hasProfile;
  final String? id;
  final String? sellerType;
  final String? legalName;
  final String? taxCode;
  final String? businessLicenseUrl;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankAccountHolder;
  final String? status; // pending_review | approved | rejected | suspended
  final String? reviewNote;
  final DateTime? submittedAt;
  final SellerShopSummaryModel? shop;

  String get normalizedStatus => (status ?? '').trim().toLowerCase();

  bool get isPending => normalizedStatus == 'pending_review';
  bool get isApproved => normalizedStatus == 'approved';
  bool get canAccessSellerChannel =>
      isApproved && shop?.status.toUpperCase() == 'ACTIVE';
  bool get isRejected => normalizedStatus == 'rejected';
  bool get isSuspended => normalizedStatus == 'suspended';

  factory SellerApplicationStatusModel.fromJson(Map<String, dynamic> json) {
    final rawShop = json['shop'];
    return SellerApplicationStatusModel(
      hasProfile: json['hasProfile'] == true,
      id: json['id']?.toString(),
      sellerType: json['sellerType']?.toString(),
      legalName: json['legalName']?.toString(),
      taxCode: json['taxCode']?.toString(),
      businessLicenseUrl: json['businessLicenseUrl']?.toString(),
      bankName: json['bankName']?.toString(),
      bankAccountNumber: json['bankAccountNumber']?.toString(),
      bankAccountHolder: json['bankAccountHolder']?.toString(),
      status: json['status']?.toString(),
      reviewNote: json['reviewNote']?.toString(),
      submittedAt: json['submittedAt'] != null
          ? DateTime.tryParse(json['submittedAt'].toString())
          : null,
      shop: rawShop is Map<String, dynamic>
          ? SellerShopSummaryModel.fromJson(rawShop)
          : null,
    );
  }
}

/// Request payload matching `RegisterSellerRequestDto` and
/// `UpdateSellerApplicationRequestDto`.
class RegisterSellerPayload {
  const RegisterSellerPayload({
    required this.sellerType,
    required this.legalName,
    required this.bankName,
    required this.bankAccountNumber,
    required this.bankAccountHolder,
    required this.shopName,
    required this.shopPhone,
    required this.contactName,
    required this.detailAddress,
    this.taxCode,
    this.businessLicenseMediaId,
    this.shopDescription,
    this.provinceId,
    this.wardId,
    this.province,
    this.ward,
  });

  final SellerEntityType sellerType;
  final String legalName;
  final String? taxCode;
  final String? businessLicenseMediaId;
  final String bankName;
  final String bankAccountNumber;
  final String bankAccountHolder;
  final String shopName;
  final String? shopDescription;
  final String shopPhone;
  final String contactName;
  final String? provinceId;
  final String? wardId;
  final String? province;
  final String? ward;
  final String detailAddress;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'sellerType': sellerType.apiValue,
      'legalName': legalName.trim(),
      if (taxCode != null && taxCode!.trim().isNotEmpty)
        'taxCode': taxCode!.trim(),
      if (businessLicenseMediaId != null &&
          businessLicenseMediaId!.trim().isNotEmpty)
        'businessLicenseMediaId': businessLicenseMediaId!.trim(),
      'bankName': bankName.trim(),
      'bankAccountNumber': bankAccountNumber.trim(),
      'bankAccountHolder': bankAccountHolder.trim(),
      'shopName': shopName.trim(),
      if (shopDescription != null && shopDescription!.trim().isNotEmpty)
        'shopDescription': shopDescription!.trim(),
      'shopPhone': shopPhone.trim(),
      'contactName': contactName.trim(),
      if (provinceId != null && provinceId!.trim().isNotEmpty)
        'provinceId': provinceId!.trim(),
      if (wardId != null && wardId!.trim().isNotEmpty) 'wardId': wardId!.trim(),
      if (province != null && province!.trim().isNotEmpty)
        'province': province!.trim(),
      if (ward != null && ward!.trim().isNotEmpty) 'ward': ward!.trim(),
      'detailAddress': detailAddress.trim(),
    };
  }
}
