/// Delivery address matching `UserAddressResponseDto` from `/me/addresses`.
class UserAddressModel {
  const UserAddressModel({
    required this.id,
    required this.recipientName,
    required this.phone,
    required this.province,
    required this.district,
    required this.ward,
    required this.street,
    required this.fullAddress,
    required this.isDefault,
    this.provinceId,
    this.wardId,
  });

  final String id;
  final String recipientName;
  final String phone;
  final String? provinceId;
  final String? wardId;
  final String province;
  final String district;
  final String ward;
  final String street;
  final String fullAddress;
  final bool isDefault;

  factory UserAddressModel.fromJson(Map<String, dynamic> json) {
    final street = json['street']?.toString() ?? '';
    final ward = json['ward']?.toString() ?? '';
    final district = json['district']?.toString() ?? '';
    final province = json['province']?.toString() ?? '';
    final fallbackFull = [street, ward, district, province]
        .where((part) => part.isNotEmpty)
        .join(', ');

    return UserAddressModel(
      id: json['id']?.toString() ?? '',
      recipientName: json['recipientName']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      provinceId: json['provinceId']?.toString(),
      wardId: json['wardId']?.toString(),
      province: province,
      district: district,
      ward: ward,
      street: street,
      fullAddress: json['fullAddress']?.toString().isNotEmpty == true
          ? json['fullAddress'].toString()
          : fallbackFull,
      isDefault: json['isDefault'] as bool? ?? false,
    );
  }
}
