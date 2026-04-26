import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../utils/constants.dart';
import '../utils/validators.dart';
import '../providers/inventory_provider.dart';
import '../repositories/cart_repository.dart';
import '../services/database_service.dart';
import 'auth_provider.dart';

const _keyCart = 'vapeshop_cart';

class CartProvider extends Cubit<int> {
  CartProvider(
    this._prefs, {
    required AuthProvider authProvider,
    required CartRepository cartRepository,
    this.inventoryProvider, // Optional for stock validation
  }) : _authProvider = authProvider,
       _cartRepository = cartRepository,
       _databaseService = DatabaseService.instance,
       super(0) {
    _lastAuthStateKey = _currentAuthStateKey;
    _authSubscription = _authProvider.stream.listen((_) {
      final nextAuthStateKey = _currentAuthStateKey;
      if (nextAuthStateKey == _lastAuthStateKey) return;
      _lastAuthStateKey = nextAuthStateKey;
      unawaited(_enqueue(_syncWithAuthState));
    });
    _ready = _enqueue(_loadInitialCart);
  }

  final SharedPreferences _prefs;
  final AuthProvider _authProvider;
  final CartRepository _cartRepository;
  final DatabaseService _databaseService;
  final InventoryProvider? inventoryProvider;
  late final StreamSubscription<int> _authSubscription;
  late final Future<void> _ready;
  String? _lastAuthStateKey;
  Future<void> _serialized = Future<void>.value();
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);
  int get itemCount => _items.fold(0, (sum, i) => sum + i.quantity);
  double get total => _items.fold(0.0, (sum, i) => sum + (i.unitPrice * i.quantity));

  Future<void> _loadInitialCart() async {
    await _loadLocalCart();
    await _syncWithAuthState();
  }

  Future<void> _loadLocalCart() async {
    try {
      final storedItems = await _cartRepository.loadLocalCart();
      if (storedItems.isNotEmpty) {
        _replaceItems(storedItems);
        await _prefs.remove(_keyCart);
        return;
      }
    } catch (e) {
      debugPrint('Load local cart error: $e');
    }

    try {
      final legacyItems = _readLegacyCart();
      _replaceItems(legacyItems);
      if (legacyItems.isNotEmpty) {
        await _databaseService.replaceCartItems(legacyItems);
        await _prefs.remove(_keyCart);
      }
    } catch (e) {
      debugPrint('Load legacy cart error: $e');
    }
  }

  Future<void> _syncWithAuthState() async {
    final authUser = firebase_auth.FirebaseAuth.instance.currentUser;
    if (!_authProvider.isLoggedIn || authUser == null) {
      try {
        _replaceItems(await _cartRepository.loadLocalCart());
      } catch (e) {
        debugPrint('Local cart sync error: $e');
        _items.clear();
        _notify();
      }
      return;
    }

    final localItems = await _cartRepository.loadLocalCart();
    if (localItems.isNotEmpty) {
      _replaceItems(localItems);
      await _cartRepository.replaceCartForUser(
        authUser: authUser,
        items: _cloneItems(localItems),
      );
      return;
    }

    try {
      final syncedItems = await _cartRepository.syncFromRemote(authUser);
      _replaceItems(syncedItems);
    } catch (e) {
      debugPrint('Remote sync error: $e - falling back to local');
      _replaceItems(localItems);
    }
  }

  Future<void> _persistCart(List<CartItem> previousItems) async {
    final currentItems = _cloneItems(_items);
    final authUser = firebase_auth.FirebaseAuth.instance.currentUser;

    try {
      if (_authProvider.isLoggedIn && authUser != null) {
        await _cartRepository.saveCartForUser(
          authUser: authUser,
          previousItems: _cloneItems(previousItems),
          currentItems: currentItems,
        );
      } else {
        await _databaseService.replaceCartItems(currentItems);
      }
    } catch (e) {
      debugPrint('Persist cart error: $e');
    }

    await _prefs.remove(_keyCart);
  }

  Future<void> addItem(CartItem item) async {
    await _ready;
    await _enqueue(() async {
      final previousItems = _cloneItems(_items);
      
      final productStock = inventoryProvider?.findById(item.productId)?.stock;
      final error = Validators.validateCartQuantity(
        item.quantity, 
        maxStock: productStock,
      );
      if (error != null) {
        debugPrint('Add item rejected: $error');
        return;
      }

      final existing = _items.indexWhere(
        (i) => i.productId == item.productId && i.flavor == item.flavor,
      );
      if (existing >= 0) {
        final newQty = _items[existing].quantity + item.quantity;
        final error = Validators.validateCartQuantity(
          newQty,
          maxStock: productStock,
        );
        if (error != null) {
          debugPrint('Quantity update rejected: $error');
          return;
        }
        _items[existing].quantity = newQty.clamp(1, kMaxCartQuantityPerItem);
      } else {
        _items.add(item.copyWith());
      }
      _notify();
      await _persistCart(previousItems);
    });
  }

  Future<void> removeItem(int index) async {
    await _ready;
    await _enqueue(() async {
      if (index < 0 || index >= _items.length) return;
      final previousItems = _cloneItems(_items);
      _items.removeAt(index);
      _notify();
      await _persistCart(previousItems);
    });
  }

  Future<void> updateQuantity(int index, int quantity) async {
    await _ready;
    await _enqueue(() async {
      if (index < 0 || index >= _items.length || quantity <= 0) return;
      
      final item = _items[index];
      final productStock = inventoryProvider?.findById(item.productId)?.stock;
      final error = Validators.validateCartQuantity(quantity, maxStock: productStock);
      if (error != null) {
        debugPrint('Update quantity rejected: $error');
        return;
      }

      final previousItems = _cloneItems(_items);
      _items[index].quantity = quantity.clamp(1, kMaxCartQuantityPerItem);
      _notify();
      await _persistCart(previousItems);
    });
  }

  Future<void> updateFlavor(int index, String flavor) async {
    await _ready;
    await _enqueue(() async {
      if (index < 0 || index >= _items.length) return;
      
      final previousItems = _cloneItems(_items);
      final currentItem = _items[index];
      final duplicateIndex = _items.indexWhere(
        (item) => item.productId == currentItem.productId && item.flavor == flavor,
      );

      if (duplicateIndex >= 0 && duplicateIndex != index) {
        final newQty = _items[duplicateIndex].quantity + currentItem.quantity;
        final productStock = inventoryProvider?.findById(currentItem.productId)?.stock;
        final error = Validators.validateCartQuantity(newQty, maxStock: productStock);
        if (error != null) {
          debugPrint('Flavor merge rejected: $error');
          return;
        }
        _items[duplicateIndex].quantity = newQty.clamp(1, kMaxCartQuantityPerItem);
        _items.removeAt(index);
      } else {
        _items[index].flavor = flavor;
      }

      _notify();
      await _persistCart(previousItems);
    });
  }

  Future<void> clear() async {
    await _ready;
    await _enqueue(() async {
      final previousItems = _cloneItems(_items);
      _items.clear();
      _notify();
      await _persistCart(previousItems);
    });
  }

  List<CartItem> _readLegacyCart() {
    final json = _prefs.getString(_keyCart);
    if (json == null) return [];
    try {
      final list = jsonDecode(json) as List;
      return list.map((entry) => CartItem.fromJson(entry)).toList();
    } catch (e) {
      debugPrint('Legacy cart parse error: $e');
      return [];
    }
  }

  List<CartItem> _cloneItems(Iterable<CartItem> items) {
    return items.map((item) => item.copyWith()).toList(growable: false);
  }

  String? get _currentAuthStateKey {
    if (!_authProvider.isLoggedIn) return null;
    return firebase_auth.FirebaseAuth.instance.currentUser?.uid;
  }

  void _replaceItems(List<CartItem> items) {
    _items.clear();
    _items.addAll(_cloneItems(items));
    _notify();
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _serialized.then((_) => operation());
    _serialized = next.then((_) {});
    return next;
  }

  @override
  Future<void> close() async {
    await _authSubscription.cancel();
    return super.close();
  }

  void _notify() {
    if (isClosed) return;
    emit(state + 1);
  }
}
