import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/order.dart';
import '../../providers/admin_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/gradient_scaffold.dart';
import '../../widgets/vape_shop_logo_image.dart';
import 'admin_order_detail_screen.dart';

enum _DateFilter { all, today, last7, last30 }

class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});
  static const String routeName = '/admin/orders';

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  OrderStatus? _statusFilter;
  _DateFilter _dateFilter = _DateFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().loadDashboardData();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matchesDate(Order o) {
    if (_dateFilter == _DateFilter.all) return true;
    final now = DateTime.now();
    final diff = now.difference(o.createdAt);
    switch (_dateFilter) {
      case _DateFilter.today:
        return o.createdAt.year == now.year &&
            o.createdAt.month == now.month &&
            o.createdAt.day == now.day;
      case _DateFilter.last7:
        return diff.inDays <= 7;
      case _DateFilter.last30:
        return diff.inDays <= 30;
      case _DateFilter.all:
        return true;
    }
  }

  List<Order> _apply(List<Order> source) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return source.where((o) {
      if (_statusFilter != null && o.status != _statusFilter) return false;
      if (!_matchesDate(o)) return false;
      if (q.isEmpty) return true;
      return o.id.toLowerCase().contains(q) ||
          o.customerEmail.toLowerCase().contains(q);
    }).toList();
  }

  Color _statusColor(OrderStatus s) {
    switch (s) {
      case OrderStatus.placed:
        return const Color(0xFF64B5F6);
      case OrderStatus.preparing:
        return const Color(0xFFFFB74D);
      case OrderStatus.shipped:
        return const Color(0xFFBA68C8);
      case OrderStatus.outForDelivery:
        return const Color(0xFF4DB6AC);
      case OrderStatus.delivered:
        return const Color(0xFF81C784);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrderProvider, int>(
      builder: (context, _) {
        final admin = context.watch<AdminProvider>();
        if (!admin.isAdminOrSeller) {
          return GradientScaffold(
            appBar: AppBar(title: const Text('Access Denied')),
            body: const Center(
              child: Text(
                'Admin access required',
                style: TextStyle(color: Colors.white),
              ),
            ),
          );
        }
        final orders = _apply(admin.allOrders);
        return GradientScaffold(
          appBar: AppBar(
            leadingWidth: 130,
            title: const Text('All Orders'),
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
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : Colors.black87,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search by order ID or email\u2026',
                      hintStyle: TextStyle(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white54
                            : Colors.black38,
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white70
                            : Colors.black45,
                      ),
                      filled: true,
                      fillColor: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.06),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _chip(
                          label: 'All',
                          selected: _statusFilter == null,
                          onTap: () => setState(() => _statusFilter = null),
                        ),
                        ...OrderStatus.values.map(
                          (s) => _chip(
                            label: s.label,
                            selected: _statusFilter == s,
                            color: _statusColor(s),
                            onTap: () => setState(
                              () => _statusFilter =
                                  _statusFilter == s ? null : s,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _dateChip('All time', _DateFilter.all),
                        _dateChip('Today', _DateFilter.today),
                        _dateChip('Last 7 days', _DateFilter.last7),
                        _dateChip('Last 30 days', _DateFilter.last30),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: orders.isEmpty
                        ? Center(
                            child: Text(
                              'No orders match your filters',
                              style: TextStyle(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white70
                                    : Colors.black54,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: orders.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final o = orders[index];
                              return _OrderTile(
                                order: o,
                                statusColor: _statusColor(o.status),
                                onTap: () {
                                  final ownerUid = context
                                          .read<OrderProvider>()
                                          .ownerUserIdForOrder(o.id) ??
                                      '';
                                  Navigator.pushNamed(
                                    context,
                                    AdminOrderDetailScreen.routeName,
                                    arguments: <String, String>{
                                      'userId': ownerUid,
                                      'orderId': o.id,
                                    },
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color? color,
  }) {
    final c = _AdaptiveColors(context);
    final accent = color ?? c.defaultAccent;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: accent.withValues(alpha: 0.25),
        backgroundColor: c.chipBackground,
        labelStyle: TextStyle(
          color: selected ? accent : c.labelUnselected,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        ),
        side: BorderSide(
          color: selected ? accent : c.chipBorder,
          width: selected ? 1.5 : 1,
        ),
        showCheckmark: false,
      ),
    );
  }

  Widget _dateChip(String label, _DateFilter filter) {
    final selected = _dateFilter == filter;
    final c = _AdaptiveColors(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _dateFilter = filter),
        selectedColor: c.defaultAccent.withValues(alpha: 0.20),
        backgroundColor: c.chipBackground,
        labelStyle: TextStyle(
          color: selected ? c.defaultAccent : c.labelUnselected,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        ),
        side: BorderSide(
          color: selected ? c.defaultAccent : c.chipBorder,
          width: selected ? 1.5 : 1,
        ),
        showCheckmark: false,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Adaptive color set — works on both light and dark backgrounds
// ---------------------------------------------------------------------------
class _AdaptiveColors {
  _AdaptiveColors(BuildContext context)
      : _dark = Theme.of(context).brightness == Brightness.dark;

  final bool _dark;

  // Fallback accent when no status color is provided
  Color get defaultAccent => _dark
      ? Colors.white
      : const Color(0xFF6B21A8); // purple — matches app brand

  // Chip fill
  Color get chipBackground => _dark
      ? Colors.white.withValues(alpha: 0.12)
      : Colors.black.withValues(alpha: 0.06);

  // Chip border when unselected
  Color get chipBorder => _dark
      ? Colors.white.withValues(alpha: 0.25)
      : Colors.black.withValues(alpha: 0.20);

  // Label when unselected
  Color get labelUnselected => _dark
      ? Colors.white70
      : Colors.black54;
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.order,
    required this.statusColor,
    required this.onTap,
  });

  final Order order;
  final Color statusColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary = isDark ? Colors.white70 : Colors.black54;
    final textTertiary = isDark ? Colors.white60 : Colors.black38;
    final cardColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.05);
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.black.withValues(alpha: 0.12);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cardBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#${order.id}',
                    style: TextStyle(
                      color: textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    order.customerEmail,
                    style: TextStyle(color: textSecondary, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          order.status.label,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatDate(order.createdAt),
                        style: TextStyle(color: textTertiary, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '\u20B1${order.total.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${order.itemCount} item${order.itemCount == 1 ? '' : 's'}',
                  style: TextStyle(color: textTertiary, fontSize: 11),
                ),
              ],
            ),
            IconButton(
              icon: Icon(Icons.chevron_right, color: textSecondary),
              onPressed: onTap,
            ),
          ],
        ),
      ),
    );
  }

  static String _formatDate(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '$mm/$dd/${d.year}';
  }
}
 