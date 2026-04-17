import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';
import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../services/database_service.dart';

const _keyOrders = 'vapeshop_orders';

class OrderProvider extends Cubit<int> {
  OrderProvider(
    this._prefs, {
    DatabaseService? databaseService,
    OrderRepository? orderRepository,
  })  : _databaseService = databaseService ?? DatabaseService.instance,
        _orderRepository = orderRepository ?? OrderRepository(),
        super(0) {
    _ready = _loadOrders();
  }

  final SharedPreferences _prefs;
  final DatabaseService _databaseService;
  final OrderRepository _orderRepository;
  late final Future<void> _ready;
  final List<Order> _orders = [];

  List<Order> get orders {
    final sorted = List<Order>.from(_orders);
    sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(sorted);
  }

  List<Order> ordersForEmail(String email) {
    final normalized = email.trim().toLowerCase();
    return orders
        .where(
          (order) => order.customerEmail.trim().toLowerCase() == normalized,
        )
        .toList();
  }

  Future<void> _loadOrders() async {
    final storedOrders = await _databaseService.getOrders();
    if (storedOrders.isNotEmpty) {
      _orders
        ..clear()
        ..addAll(storedOrders);
      _notify();
      return;
    }

    final legacyOrders = _readLegacyOrders();
    _orders
      ..clear()
      ..addAll(legacyOrders);

    if (legacyOrders.isNotEmpty) {
      await _databaseService.replaceOrders(legacyOrders);
      await _prefs.remove(_keyOrders);
    }

    _notify();
  }

  Future<Order> placeOrder({
    required String customerEmail,
    required List<CartItem> items,
    required double subtotal,
    required double shippingFee,
    required double discount,
    required double total,
    required String paymentMethod,
    required String shippingMethod,
    required String deliveryAddress,
    String? notes,
  }) async {
    await _ready;
    final timestamp = DateTime.now();
    final order = Order(
      id: _buildOrderId(timestamp),
      customerEmail: customerEmail.trim().toLowerCase(),
      createdAt: timestamp,
      items: items.map((item) => item.copyWith()).toList(),
      subtotal: subtotal,
      shippingFee: shippingFee,
      discount: discount,
      total: total,
      paymentMethod: paymentMethod,
      shippingMethod: shippingMethod,
      deliveryAddress: deliveryAddress,
      notes: notes == null || notes.trim().isEmpty ? null : notes.trim(),
    );
    _orders.insert(0, order);
    final authUser = firebase_auth.FirebaseAuth.instance.currentUser;
    if (authUser != null) {
      await _orderRepository.saveOrder(authUser: authUser, order: order);
    } else {
      await _databaseService.insertOrder(order);  // Fallback for anonymous
    }
    _notify();
    return order;
  }

  Future<void> advanceOrderStatus(String orderId) async {
    await _ready;
    final index = _orders.indexWhere((order) => order.id == orderId);
    if (index < 0) return;
    final current = _orders[index];
    if (current.status == OrderStatus.delivered) return;
    final nextStatus = OrderStatusX.fromJsonValue(OrderStatus.values[current.status.index + 1].name);
    _orders[index] = current.copyWith(status: nextStatus);
    final authUser = firebase_auth.FirebaseAuth.instance.currentUser;
    if (authUser != null) {
      await _orderRepository.updateOrderStatus(
        authUser: authUser, orderId: orderId, status: nextStatus);
    } else {
      await _databaseService.updateOrderStatus(orderId, nextStatus);
    }
    _notify();
  }

  List<Order> _readLegacyOrders() {
    final json = _prefs.getString(_keyOrders);
    if (json == null) return [];

    try {
      final list = jsonDecode(json) as List<dynamic>;
      return list
          .map((entry) => Order.fromJson(entry as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static String _buildOrderId(DateTime timestamp) {
    final year = timestamp.year;
    final month = timestamp.month.toString().padLeft(2, '0');
    final day = timestamp.day.toString().padLeft(2, '0');
    final suffix = (timestamp.millisecondsSinceEpoch % 1000000)
        .toString()
        .padLeft(6, '0');
    return 'CD-$year$month$day-$suffix';
  }

  void _notify() {
    if (isClosed) return;
    emit(state + 1);
  }
}

