import 'dart:async';
import 'package:flutter/foundation.dart';
import '../utils/constants.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import 'auth_provider.dart';

class OrderProvider extends Cubit<int> {
  OrderProvider({required AuthProvider authProvider})
      : _authProvider = authProvider,
        super(0) {
    _authSubscription = authProvider.stream.listen((_) => _syncOrders());
    _syncOrders();
  }

  final AuthProvider _authProvider;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  StreamSubscription<int>? _authSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ordersStreamSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _adminOrdersStreamSubscription;

  final List<Order> _orders = [];
  DocumentSnapshot? _lastUserOrderDoc;
  bool _hasMoreUserOrders = true;
  final List<Order> _adminOrders = [];
  final Map<String, String> _adminOrderOwners = {};

  final List<DateTime> _lastOrderTimestamps = [];
  
  List<Order> get orders => List.unmodifiable(_getSortedOrders(_orders));
  bool get hasMoreUserOrders => _hasMoreUserOrders;
  List<Order> get adminOrders => List.unmodifiable(_getSortedOrders(_adminOrders));

  String? ownerUserIdForOrder(String orderId) => _adminOrderOwners[orderId];

  List<Order> ordersForEmail(String email) {
    final normalized = email.trim().toLowerCase();
    return orders
        .where((o) => o.customerEmail.trim().toLowerCase() == normalized)
        .toList();
  }

  List<Order> _getSortedOrders(List<Order> list) {
    final sorted = List<Order>.from(list);
    sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }

  Future<void> _syncOrders() async {
    final user = _authProvider.user;
    if (user == null) {
      _resetOrdersState();
      _notify();
      return;
    }
    _loadOrders(user.id);
    if (user.isAdminOrSeller) {
      _streamAdminOrders();
    }
  }

  void _resetOrdersState() {
    _orders.clear();
    _lastUserOrderDoc = null;
    _hasMoreUserOrders = true;
    _adminOrders.clear();
    _adminOrderOwners.clear();
    _ordersStreamSubscription?.cancel();
    _adminOrdersStreamSubscription?.cancel();
  }

  void _loadOrders(String uid) {
    _ordersStreamSubscription?.cancel();
    _orders.clear();
    _lastUserOrderDoc = null;
    _hasMoreUserOrders = true;

    _ordersStreamSubscription = _firestore
        .collection('users')
        .doc(uid)
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .limit(kDefaultPageSize)
        .snapshots()
        .listen(
      (snapshot) {
        _orders.clear();
        for (final doc in snapshot.docs) {
          _orders.add(Order.fromJson({
            'id': doc.id,
            ...doc.data(),
          }));
        }
        _notify();
      },
      onError: (Object error, StackTrace stack) {
        debugPrint('Orders stream error: $error');
        _notify();
      },
    );
  }

  Future<bool> loadMoreUserOrders(String uid) async {
    if (!_hasMoreUserOrders || _lastUserOrderDoc == null) return false;

    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .startAfterDocument(_lastUserOrderDoc!)
          .limit(kDefaultPageSize)
          .get();

      _lastUserOrderDoc = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
      _hasMoreUserOrders = snapshot.docs.isNotEmpty;

      for (final doc in snapshot.docs) {
        _orders.add(Order.fromJson({
          'id': doc.id,
          ...doc.data(),
        }));
      }
      _notify();
      return true;
    } catch (e) {
      debugPrint('Load more orders error: $e');
      return false;
    }
  }

  void _streamAdminOrders() {
    _adminOrdersStreamSubscription?.cancel();
    _adminOrders.clear();
    _adminOrderOwners.clear();

    _adminOrdersStreamSubscription = _firestore
        .collectionGroup('orders')
        .orderBy('createdAt', descending: true)
        .limit(kAdminOrdersLimit)
        .snapshots()
        .listen(
      (snapshot) {
        _adminOrders.clear();
        _adminOrderOwners.clear();
        for (final doc in snapshot.docs) {
          final data = doc.data();
          _adminOrders.add(Order.fromJson({
            'id': doc.id,
            ...data,
          }));
          final ownerUid = doc.reference.parent.parent?.id;
          if (ownerUid != null) {
            _adminOrderOwners[doc.id] = ownerUid;
          }
        }
        _notify();
      },
      onError: (Object error, StackTrace stack) {
        debugPrint('Admin orders error: $error');
        _notify();
      },
    );
  }

  Future<void> loadAllOrders() async {
    final user = _authProvider.user;
    if (user == null || !user.isAdminOrSeller) return;
    _streamAdminOrders();
  }

  /// Places a new order. Payment status is set to 'pending' by default.
  Future<Order> placeOrder({
    required String customerEmail,
    String? customerPhone,
    required List<CartItem> items,
    required double subtotal,
    required double shippingFee,
    required double discount,
    required double total,
    required String paymentMethod,
    required String shippingMethod,
    required String deliveryAddress,
    String? notes,
    String paymentStatus = 'pending',
    String? paymentLinkId,
  }) async {
    final authUser = firebase_auth.FirebaseAuth.instance.currentUser;
    if (authUser == null) throw Exception('Must be logged in');

    _enforceRateLimit();

    customerEmail = customerEmail.trim().toLowerCase();
    customerPhone = customerPhone?.trim();
    deliveryAddress = deliveryAddress.trim();
    notes = notes?.trim();

    final timestamp = DateTime.now();
    final orderId = _buildOrderId(timestamp);
    
    final order = Order(
      id: orderId,
      customerEmail: customerEmail,
      customerPhone: customerPhone,
      createdAt: timestamp,
      items: List<CartItem>.from(items.map((i) => i.copyWith())),
      subtotal: subtotal,
      shippingFee: shippingFee,
      discount: discount,
      total: total,
      paymentMethod: paymentMethod,
      shippingMethod: shippingMethod,
      deliveryAddress: deliveryAddress,
      notes: notes?.isNotEmpty == true ? notes : null,
      paymentStatus: paymentStatus,
      paymentLinkId: paymentLinkId,
    );

    await _firestore.runTransaction((transaction) async {
      for (final item in order.items) {
        final productSnap = await transaction.get(
          _firestore.collection('products').doc(item.productId),
        );
        if (!productSnap.exists) {
          throw Exception('Product ${item.productName} not found');
        }
        final stock = (productSnap.data()?['stock'] as num?)?.toInt() ?? 0;
        if (stock < item.quantity) {
          throw Exception('Sorry, only $stock ${item.productName} available');
        }
      }

      for (final item in order.items) {
        transaction.update(
          _firestore.collection('products').doc(item.productId),
          {'stock': FieldValue.increment(-item.quantity)},
        );
      }

      transaction.set(
        _firestore.collection('users').doc(authUser.uid).collection('orders').doc(orderId),
        order.toJson(),
      );
    });

    _recordOrderTimestamp();
    _notify();
    return order;
  }

  void _enforceRateLimit() {
    final now = DateTime.now();
    _lastOrderTimestamps.removeWhere((t) => now.difference(t) > kOrderRateLimitDuration);
    if (_lastOrderTimestamps.length >= kMaxOrdersPerMinute) {
      throw Exception('Too many orders. Wait 1 minute.');
    }
  }

  void _recordOrderTimestamp() => _lastOrderTimestamps.add(DateTime.now());

  /// Updates the payment status of an order (admin only).
  Future<void> updatePaymentStatus(String orderId, String userId, String status) async {
    final user = _authProvider.user;
    if (user == null || !user.isAdminOrSeller) throw Exception('Admin required');

    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('orders')
          .doc(orderId)
          .update({'paymentStatus': status});
    } catch (e) {
      debugPrint('Update payment status failed: $e');
      rethrow;
    }
  }

  Future<void> updateOrderStatus(String orderId, String userId, OrderStatus status) async {
    final user = _authProvider.user;
    if (user == null || !user.isAdminOrSeller) throw Exception('Admin required');

    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('orders')
          .doc(orderId)
          .update({'status': status.name});
    } catch (e) {
      debugPrint('Update status failed: $e');
      rethrow;
    }
  }

  static String _buildOrderId(DateTime t) {
    final month = t.month.toString().padLeft(2, '0');
    final day = t.day.toString().padLeft(2, '0');
    final suffix = (t.millisecondsSinceEpoch % 1000000).toString().padLeft(6, '0');
    return 'CD-${t.year}$month$day-$suffix';
  }

  void _notify() {
    if (isClosed) return;
    emit(state + 1);
  }

  @override
  Future<void> close() async {
    await _ordersStreamSubscription?.cancel();
    await _adminOrdersStreamSubscription?.cancel();
    await _authSubscription?.cancel();
    return super.close();
  }
}