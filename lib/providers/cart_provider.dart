import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';
import '../repositories/cart_repository.dart';
import '../services/database_service.dart';
import 'auth_provider.dart';

const _keyCart = 'vapeshop_cart';

class CartProvider extends Cubit<int> {
  CartProvider(
    this._prefs, {
    required AuthProvider authProvider,
    required CartRepository cartRepository,
  }) : _authProvider = authProvider,
       _cartRepository = cartRepository,
       _databaseService = DatabaseService.instance,
       super(0) {
    _lastAuthStateKey = _currentAuthStateKey;
    _authSubscription = _authProvider.stream.listen((_) {
      final nextAuthStateKey = _currentAuthStateKey;
      if (nextAuthStateKey == _lastAuthStateKey) {
        return;
      }
      _lastAuthStateKey = nextAuthStateKey;
      unawaited(_enqueue(_syncWithAuthState));
    });
    _ready = _enqueue(_loadInitialCart);
  }

  final SharedPreferences _prefs;
  final AuthProvider _authProvider;
  final CartRepository _cartRepository;
  final DatabaseService _databaseService;
  late final StreamSubscription<int> _authSubscription;
  late final Future<void> _ready;
  String? _lastAuthStateKey;
  Future<void> _serialized = Future<void>.value();
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);
  int get itemCount => _items.fold(0, (sum, i) => sum + i.quantity);
  double get total =>
      _items.fold(0.0, (sum, i) => sum + (i.unitPrice * i.quantity));

  Future<void> _loadInitialCart() async {
    await _loadLocalCart();
    await _syncWithAuthState();
  }

  Future<void> _loadLocalCart() async {
    final storedItems = await _cartRepository.loadLocalCart();
    if (storedItems.isNotEmpty) {
      _replaceItems(storedItems);
      await _prefs.remove(_keyCart);
      return;
    }

    final legacyItems = _readLegacyCart();
    _replaceItems(legacyItems);

    if (legacyItems.isNotEmpty) {
      await _databaseService.replaceCartItems(legacyItems);
      await _prefs.remove(_keyCart);
    }
  }

  Future<void> _syncWithAuthState() async {
    final authUser = firebase_auth.FirebaseAuth.instance.currentUser;
    if (!_authProvider.isLoggedIn || authUser == null) {
      _replaceItems(await _cartRepository.loadLocalCart());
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
    } catch (_) {
      _replaceItems(await _cartRepository.loadLocalCart());
    }
  }

  Future<void> _persistCart(List<CartItem> previousItems) async {
    final currentItems = _cloneItems(_items);
    final authUser = firebase_auth.FirebaseAuth.instance.currentUser;

    if (_authProvider.isLoggedIn && authUser != null) {
      // Firestore-first for logged-in (real-time)
      await _cartRepository.saveCartForUser(
        authUser: authUser,
        previousItems: _cloneItems(previousItems),
        currentItems: currentItems,
      );
    } else {
      // Local-only transient for anonymous add/remove (no sync needed)
      await _databaseService.replaceCartItems(currentItems);
    }

    await _prefs.remove(_keyCart);
  }

  Future<void> addItem(CartItem item) async {
    await _ready;
    await _enqueue(() async {
      final previousItems = _cloneItems(_items);
      final existing = _items.indexWhere(
        (i) => i.productId == item.productId && i.flavor == item.flavor,
      );
      if (existing >= 0) {
        _items[existing].quantity += item.quantity;
      } else {
        _items.add(item.copyWith());
      }
      _notify();
      // Local always succeeds offline/online
      await _persistCart(previousItems);
    });
  }

  Future<void> removeItem(int index) async {
    await _ready;
    await _enqueue(() async {
      if (index < 0 || index >= _items.length) {
        return;
      }
      final previousItems = _cloneItems(_items);
      _items.removeAt(index);
      _notify();
      // Local always succeeds offline/online
      await _persistCart(previousItems);
    });
  }

  Future<void> updateQuantity(int index, int quantity) async {
    await _ready;
    await _enqueue(() async {
      if (index < 0 || index >= _items.length || quantity <= 0) {
        return;
      }
      final previousItems = _cloneItems(_items);
      _items[index].quantity = quantity;
      _notify();
      // Local always succeeds offline/online
      await _persistCart(previousItems);
    });
  }

  Future<void> updateFlavor(int index, String flavor) async {
    await _ready;
    await _enqueue(() async {
      if (index < 0 || index >= _items.length) {
        return;
      }
      final previousItems = _cloneItems(_items);
      final currentItem = _items[index];
      final duplicateIndex = _items.indexWhere(
        (item) =>
            item.productId == currentItem.productId && item.flavor == flavor,
      );

      if (duplicateIndex >= 0 && duplicateIndex != index) {
        _items[duplicateIndex].quantity += currentItem.quantity;
        _items.removeAt(index);
      } else {
        _items[index].flavor = flavor;
      }

      _notify();
      // Local always succeeds offline/online
      await _persistCart(previousItems);
    });
  }

  Future<void> clear() async {
    await _ready;
    await _enqueue(() async {
      final previousItems = _cloneItems(_items);
      _items.clear();
      _notify();
      // Local always succeeds offline/online
      await _persistCart(previousItems);
    });
  }

  List<CartItem> _readLegacyCart() {
    final json = _prefs.getString(_keyCart);
    if (json == null) return [];

    try {
      final list = jsonDecode(json) as List<dynamic>;
      return list
          .map((entry) => CartItem.fromJson(entry as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  List<CartItem> _cloneItems(Iterable<CartItem> items) {
    return items.map((item) => item.copyWith()).toList(growable: false);
  }

  String? get _currentAuthStateKey {
    if (!_authProvider.isLoggedIn) {
      return null;
    }
    return firebase_auth.FirebaseAuth.instance.currentUser?.uid;
  }

  void _replaceItems(List<CartItem> items) {
    _items
      ..clear()
      ..addAll(_cloneItems(items));
    _notify();
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _serialized.then((_) => operation());
    _serialized = next
        .catchError((Object _, StackTrace stackTrace) {})
        .then((_) {});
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
