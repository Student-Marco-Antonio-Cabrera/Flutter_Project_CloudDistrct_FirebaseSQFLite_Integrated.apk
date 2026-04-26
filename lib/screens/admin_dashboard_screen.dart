import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../providers/admin_provider.dart';
import '../widgets/admin/orders_status_chart.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/vape_shop_logo_image.dart';
import 'admin/admin_order_detail_screen.dart';
import 'admin/admin_orders_screen.dart';
import 'admin/inventory_management_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});
  static const String routeName = '/admin-dashboard';

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().loadDashboardData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final adminProvider = context.watch<AdminProvider>();

    if (!adminProvider.isAdminOrSeller) {
      return GradientScaffold(
        appBar: AppBar(title: const Text('Access Denied')),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.admin_panel_settings,
                  size: 64, color: Colors.white70),
              SizedBox(height: 16),
              Text(
                'Admin access required',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
            ],
          ),
        ),
      );
    }

    final totalOrders = adminProvider.totalOrders;
    final totalRevenue = adminProvider.totalRevenue;
    final ordersByStatus = adminProvider.ordersByStatus;
    final allOrders = adminProvider.allOrders;
    final recentOrders = allOrders.take(5).toList();

    return GradientScaffold(
      appBar: AppBar(
        leadingWidth: 130,
        title: const Text('Admin Dashboard'),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
            const SizedBox(
              width: 72,
              height: 28,
              child: VapeShopLogoImage(maxWidth: 72, maxHeight: 28),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                context.read<AdminProvider>().loadDashboardData(),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async =>
              context.read<AdminProvider>().loadDashboardData(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // ── Stats Cards ────────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: 'Total Orders',
                      value: totalOrders.toString(),
                      icon: Icons.shopping_cart,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      title: 'Revenue',
                      value: '₱${totalRevenue.toStringAsFixed(2)}',
                      icon: Icons.attach_money,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Quick Navigation ──────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: _NavCard(
                      icon: Icons.inventory_2_outlined,
                      label: 'Inventory',
                      subtitle: 'Manage stock',
                      onTap: () => Navigator.pushNamed(
                        context,
                        InventoryManagementScreen.routeName,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _NavCard(
                      icon: Icons.receipt_long_outlined,
                      label: 'All Orders',
                      subtitle: 'Search & filter',
                      onTap: () => Navigator.pushNamed(
                        context,
                        AdminOrdersScreen.routeName,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Orders by Status (Bar chart) ──────────────────────────
              _SectionCard(
                title: 'Orders by Status',
                icon: Icons.bar_chart,
                child: OrdersStatusBarChart(data: ordersByStatus),
              ),
              const SizedBox(height: 14),

              // ── Status Distribution (Donut) ───────────────────────────
              _SectionCard(
                title: 'Status Distribution',
                icon: Icons.pie_chart_outline,
                child: OrdersStatusDonut(data: ordersByStatus),
              ),
              const SizedBox(height: 14),

              // ── Revenue Trend ─────────────────────────────────────────
              _SectionCard(
                title: 'Revenue (Last 7 Days)',
                icon: Icons.show_chart,
                child: RevenueTrendChart(orders: allOrders, days: 7),
              ),
              const SizedBox(height: 16),

              // ── Recent Orders ─────────────────────────────────────────
              _SectionCard(
                title: 'Recent Orders',
                icon: Icons.history,
                trailing: TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AdminOrdersScreen.routeName,
                  ),
                  child: const Text(
                    'See all',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                child: recentOrders.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Text(
                            'No orders yet.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      )
                    : Column(
                        children: recentOrders.map((order) {
                          return ListTile(
                            onTap: () => Navigator.pushNamed(
                              context,
                              AdminOrderDetailScreen.routeName,
                              arguments: <String, String>{
                                'userId': '',
                                'orderId': order.id,
                              },
                            ),
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.2),
                              child: Text(
                                order.status.name.isNotEmpty
                                    ? order.status.name[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            title: Text(
                              '#${order.id}',
                              style: const TextStyle(color: Colors.white),
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              order.customerEmail,
                              style: const TextStyle(color: Colors.white70),
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '₱${order.total.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  color: Colors.white70,
                                  size: 18,
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Stat Card ─────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.2),
            Colors.white.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 28, color: Colors.white),
          const SizedBox(height: 6),
          FittedBox(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            title,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ── Nav Card ──────────────────────────────────────────────────────────────

class _NavCard extends StatelessWidget {
  const _NavCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white70),
          ],
        ),
      ),
    );
  }
}

// ── Section Card ──────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
