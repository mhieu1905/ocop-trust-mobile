import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import 'seller_onboarding_models.dart';

/// Seller onboarding API wired to `GET /seller/status`,
/// `POST /seller/register`, and `PUT /seller/application`.
class SellerOnboardingApi {
  SellerOnboardingApi(this._apiClient);

  final ApiClient _apiClient;

  Future<SellerApplicationStatusModel> getStatus() async {
    final response = await _apiClient.get<SellerApplicationStatusModel>(
      '/seller/status',
      parser: (raw) => SellerApplicationStatusModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<SellerApplicationStatusModel> register(
    RegisterSellerPayload payload,
  ) async {
    final response = await _apiClient.post<SellerApplicationStatusModel>(
      '/seller/register',
      data: payload.toJson(),
      parser: (raw) => SellerApplicationStatusModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<SellerApplicationStatusModel> resubmitApplication(
    RegisterSellerPayload payload,
  ) async {
    final response = await _apiClient.put<SellerApplicationStatusModel>(
      '/seller/application',
      data: payload.toJson(),
      parser: (raw) => SellerApplicationStatusModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }
}

final sellerOnboardingApiProvider = Provider<SellerOnboardingApi>((ref) {
  return SellerOnboardingApi(ref.watch(apiClientProvider));
});

/// Loads the authenticated user's current seller onboarding application status.
final sellerApplicationStatusProvider =
    FutureProvider.autoDispose<SellerApplicationStatusModel>((ref) async {
  ref.watch(authControllerProvider.select((state) => state.user?.id));
  return ref.watch(sellerOnboardingApiProvider).getStatus();
});
