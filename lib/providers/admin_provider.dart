import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/order.dart';
import 'auth_provider.dart';
import 'order_provider.dart';

class AdminProvider extends Cubit<int> {
  AdminProvider({
    required this.authProvider,
    required this.orderProvider,
  }) : super(0) {
    _authSubscription = authProvider.stream.listen((_) => _onAuthChanged());
  }

  final AuthProvider authProvider;
  final OrderProvider orderProvider;
  StreamSubscription<int>? _authSubscription;

  List<Order> get allOrders => orderProvider.adminOrders.cast<Order>();
  
  bool get isAdminOrSeller => authProvider.user?.isAdminOrSeller ?? false;
  
  int get totalOrders => allOrders.length;
  
  double get totalRevenue => allOrders.fold<double>(
    0.0, 
    (sum, order) => sum + order.total,
  );
  
  Map<OrderStatus, int> get ordersByStatus {
    final map = <OrderStatus, int>{};
    for (final status in OrderStatus.values) {
      map[status] = allOrders.where((o) => o.status == status).length;
    }
    return map;
  }

  /// Load dashboard data - delegates to OrderProvider
  Future<void> loadDashboardData() async {
    if (!isAdminOrSeller) {
      emit(state + 1);
      return;
    }
    await orderProvider.loadAllOrders();
    emit(state + 1);
  }

  /// Update order status - delegates to OrderProvider  
  Future<void> updateOrderStatus(String orderId, String userId, OrderStatus status) async {
    if (!isAdminOrSeller) {
      throw Exception('Admin role required');
    }
    await orderProvider.updateOrderStatus(orderId, userId, status);
  }

  void _onAuthChanged() {
    if (isAdminOrSeller) {
      unawaited(loadDashboardData());
    }
    emit(state + 1);
  }

  @override
  Future<void> close() async {
    await _authSubscription?.cancel();
    return super.close();
  }
}