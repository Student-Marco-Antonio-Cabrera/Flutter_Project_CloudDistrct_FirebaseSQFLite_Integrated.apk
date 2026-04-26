import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import 'auth_provider.dart';

/// Simple state for inventory view.
class InventoryState {
  const InventoryState({
    this.products = const <Product>[],
    this.isLoading = false,
    this.error,
  });

  final List<Product> products;
  final bool isLoading;
  final String? error;

  InventoryState copyWith({
    List<Product>? products,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return InventoryState(
      products: products ?? this.products,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Cubit that keeps live product catalog + admin stock mutations with transactions.
class InventoryProvider extends Cubit<InventoryState> {
  InventoryProvider({
    required ProductRepository productRepository,
    required AuthProvider authProvider,
  })  : _repo = productRepository,
        _auth = authProvider,
        super(const InventoryState(isLoading: true)) {
    _subscribe();
  }

  final ProductRepository _repo;
  final AuthProvider _auth;
  StreamSubscription<List<Product>>? _sub;

  bool get isAdminOrSeller => _auth.user?.isAdminOrSeller ?? false;

  void _subscribe() {
    _sub?.cancel();
    emit(state.copyWith(isLoading: true, clearError: true));
    _sub = _repo.watchCatalog().listen(
      (products) {
        final sorted = List<Product>.from(products)
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        emit(state.copyWith(
          products: sorted,
          isLoading: false,
          clearError: true,
        ));
      },
      onError: (Object err, StackTrace? stack) {
        debugPrint('Inventory stream error: $err');
        emit(state.copyWith(isLoading: false, error: err.toString()));
      },
    );
  }

  /// Force refresh catalog.
  Future<void> refresh() async {
    try {
      final list = await _repo.loadCatalog();
      final sorted = List<Product>.from(list)
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      emit(state.copyWith(
        products: sorted,
        isLoading: false,
        clearError: true,
      ));
    } catch (e) {
      debugPrint('Inventory refresh error: $e');
      emit(state.copyWith(isLoading: false, error: e.toString()));
    }
  }

  /// Replace stock count. Transaction + admin check.
  Future<void> updateStock(String productId, int newStock) async {
    if (!isAdminOrSeller) throw StateError('Admin role required');
    if (newStock < 0) throw ArgumentError('Stock cannot be negative');

    await _firestore.runTransaction((transaction) async {
      final docRef = _firestore.collection('products').doc(productId);
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw StateError('Product $productId not found');
      transaction.update(docRef, {'stock': newStock});
    });
  }

  /// Adjust stock transactionally.
  Future<int> adjustStock(String productId, int delta) async {
    if (!isAdminOrSeller) throw StateError('Admin role required');

    return await _firestore.runTransaction<int>((transaction) async {
      final docRef = _firestore.collection('products').doc(productId);
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw StateError('Product $productId not found');

      final currentStock = (snapshot.data()?['stock'] as num?)?.toInt() ?? 0;
      final newStock = (currentStock + delta).clamp(0, 999999);
      transaction.update(docRef, {'stock': newStock});
      return newStock;
    });
  }

  /// Stock deduction for orders (used by OrderProvider).
  static Future<void> deductStockForOrder(
    FirebaseFirestore firestore,
    List<CartItem> items,
  ) async {
    await firestore.runTransaction((transaction) async {
      for (final item in items) {
        final docRef = firestore.collection('products').doc(item.productId);
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw StateError('Product ${item.productId} not found');
        }
        final stock = (snapshot.data()?['stock'] as num?)?.toInt() ?? 0;
        if (stock < item.quantity) {
          throw StateError('Sorry, only $stock units of ${item.productName} available');
        }
        transaction.update(docRef, {'stock': FieldValue.increment(-item.quantity)});
      }
    });
  }

  Product? findById(String productId) {
    for (final p in state.products) {
      if (p.id == productId) return p;
    }
    return null;
  }

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
