import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/cart_api.dart';
import '../data/cart_models.dart';

/// Manages authenticated user's multi-vendor shopping cart state.
class CartController extends AsyncNotifier<CartModel> {
  @override
  Future<CartModel> build() async {
    final authState = ref.watch(authControllerProvider);
    if (!authState.isAuthenticated) {
      return CartModel.empty;
    }
    return ref.watch(cartApiProvider).getCart();
  }

  Future<void> refresh() async {
    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated) {
      state = const AsyncValue.data(CartModel.empty);
      return;
    }
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(cartApiProvider).getCart());
  }

  Future<void> updateQuantity({
    required String itemId,
    required int quantity,
  }) async {
    final updated = await ref.read(cartApiProvider).updateItemQuantity(
          itemId: itemId,
          quantity: quantity,
        );
    state = AsyncValue.data(updated);
  }

  Future<void> removeItem(String itemId) async {
    final updated = await ref.read(cartApiProvider).removeItem(itemId);
    state = AsyncValue.data(updated);
  }

  Future<void> clearCart() async {
    await ref.read(cartApiProvider).clearCart();
    state = const AsyncValue.data(CartModel.empty);
  }
}

final cartControllerProvider =
    AsyncNotifierProvider<CartController, CartModel>(CartController.new);
