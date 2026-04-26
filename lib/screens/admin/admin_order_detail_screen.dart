import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/order.dart';
import '../../models/cart_item.dart';
import '../../providers/admin_provider.dart';
import '../../providers/order_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/gradient_scaffold.dart';
import '../../widgets/vape_shop_logo_image.dart';

class AdminOrderDetailScreen extends StatelessWidget {
  const AdminOrderDetailScreen({super.key});
  static const String routeName = '/admin/order-detail';

  @override
  Widget build(BuildContext context) {
    final arguments = ModalRoute.of(context)!.settings.arguments as Map<String, String>;
    final userId = arguments['userId'] as String;
    final orderId = arguments['orderId'] as String;

    return BlocBuilder<OrderProvider, int>(
      builder: (context, state) {
        final orderProvider = context.watch<OrderProvider>();
        final order = orderProvider.adminOrders.cast<Order?>().firstWhere(
          (o) => o!.id == orderId, 
          orElse: () => null,
        ) ?? orderProvider.orders.cast<Order?>().firstWhere(
          (o) => o!.id == orderId, 
          orElse: () => null,
        );

        if (order == null) {
          return GradientScaffold(
            appBar: AppBar(title: const Text('Order Not Found')),
            body: const Center(child: Text('Order not found', style: TextStyle(color: Colors.white))),
          );
        }

        return GradientScaffold(
          appBar: AppBar(
            leadingWidth: 130,
            title: Text('Order #${order.id}', style: const TextStyle(fontWeight: FontWeight.bold)),
            leading: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 72, height: 28, child: VapeShopLogoImage(maxWidth: 72, maxHeight: 28)),
              ],
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CustomerInfoCard(order: order),
                  const SizedBox(height: 16),
                  _OrderSummaryCard(order: order),
                  const SizedBox(height: 16),
                  _ItemsList(items: order.items),
                  const SizedBox(height: 16),
                  _StatusUpdateCard(
                    orderId: orderId,
                    userId: userId,
                    currentStatus: order.status,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CustomerInfoCard extends StatelessWidget {
  const _CustomerInfoCard({required this.order});

  final Order order;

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
              Icon(Icons.person, color: Colors.white, size: 24),
              const SizedBox(width: 12),
              const Text('Customer Info', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 16),
          _InfoRow(icon: Icons.email, label: 'Email', value: order.customerEmail),
          if (order.customerPhone != null) ...[
            const SizedBox(height: 8),
            _InfoRow(icon: Icons.phone, label: 'Phone', value: order.customerPhone!),
          ],
          const SizedBox(height: 8),
          _InfoRow(icon: Icons.location_on, label: 'Delivery Address', value: order.deliveryAddress, multiline: true),
          const SizedBox(height: 8),
          _MapButton(address: order.deliveryAddress),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.multiline = false,
    this.isBold = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool multiline;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.8), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
                  ),
                  maxLines: multiline ? 3 : 1,
                  overflow: multiline ? TextOverflow.ellipsis : TextOverflow.visible,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Map Button ─────────────────────────────────────────────────────────────────
// Tries forward-geocoding the address for precise coords; falls back to a
// Google Maps address search URL so it always works even without GPS coords.
 
class _MapButton extends StatefulWidget {
  const _MapButton({required this.address});
  final String address;
 
  @override
  State<_MapButton> createState() => _MapButtonState();
}
 
class _MapButtonState extends State<_MapButton> {
  bool _loading = false;
 
  Future<void> _openMap() async {
    if (_loading) return;
    setState(() => _loading = true);
 
    try {
      final coords = await LocationService().forwardGeocodeAddress(widget.address);
 
      Uri mapUri;
      if (coords != null) {
        // Precise pin with label
        final encoded = Uri.encodeComponent(widget.address);
        mapUri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=${coords.lat},${coords.lng}&query_place_id=$encoded',
        );
      } else {
        // Fallback: address text search (always works)
        final encoded = Uri.encodeComponent(widget.address);
        mapUri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=$encoded',
        );
      }
 
      if (!await launchUrl(mapUri, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open Maps. Is Google Maps installed?')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening map: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
 
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : _openMap,
        icon: _loading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
              )
            : const Icon(Icons.map_outlined, size: 18),
        label: Text(_loading ? 'Locating…' : 'View Location on Map'),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
 
class _OrderSummaryCard extends StatelessWidget {
  const _OrderSummaryCard({required this.order});

  final Order order;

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
              Icon(Icons.receipt_long, color: Colors.white, size: 24),
              const SizedBox(width: 12),
              const Text('Order Summary', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 16),
          _InfoRow(icon: Icons.credit_card, label: 'Payment', value: order.paymentMethod.toUpperCase()),
          const SizedBox(height: 8),
          _InfoRow(icon: Icons.local_shipping, label: 'Shipping', value: order.shippingMethod),
          const SizedBox(height: 8),
          _InfoRow(icon: Icons.attach_money, label: 'Total', value: '₱${order.total.toStringAsFixed(2)}', isBold: true),
          const SizedBox(height: 16),
          if (order.notes != null) ...[
            Text('Notes:', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                order.notes!,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _ItemsList extends StatelessWidget {
  const _ItemsList({required this.items});

  final List<CartItem> items;

  @override
  Widget build(BuildContext context) {
    final itemCount = items.fold<int>(0, (total, item) => total + item.quantity);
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
              Icon(Icons.shopping_bag, color: Colors.white, size: 24),
              const SizedBox(width: 12),
              Text('$itemCount items', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 16),
          ...items.map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.image, color: Colors.white.withValues(alpha: 0.5)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.productName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        Text('Qty: ${item.quantity}', style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                        Text('₱${(item.unitPrice).toStringAsFixed(0)} each', style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
                        Text('Total: ₱${((item.unitPrice) * (item.quantity)).toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )),
        ],
      ),
    );
  }
}

class _StatusUpdateCard extends StatefulWidget {
  const _StatusUpdateCard({
    required this.orderId,
    required this.userId,
    required this.currentStatus,
  });

  final String orderId;
  final String userId;
  final OrderStatus currentStatus;

  @override
  State<_StatusUpdateCard> createState() => _StatusUpdateCardState();
}

class _StatusUpdateCardState extends State<_StatusUpdateCard> {
  OrderStatus _selectedStatus = OrderStatus.placed;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.currentStatus;
  }

  Future<void> _updateStatus() async {
    if (_selectedStatus == widget.currentStatus) return;

    try {
      await context.read<AdminProvider>().updateOrderStatus(widget.orderId, widget.userId, _selectedStatus);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status updated to ${_selectedStatus.label}')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e')),
      );
    }
  }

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
              Icon(Icons.update, color: Colors.white, size: 24),
              const SizedBox(width: 12),
              const Text('Update Status', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<OrderStatus>(
            initialValue: _selectedStatus,
            decoration: InputDecoration(
              labelText: 'Order Status',
              prefixIcon: Icon(Icons.inventory_2, color: Colors.white.withValues(alpha: 0.7)),
              fillColor: Colors.white.withValues(alpha: 0.1),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
              ),
            ),
 
            items: OrderStatus.values.map<DropdownMenuItem<OrderStatus>>((status) => DropdownMenuItem<OrderStatus>(
              value: status,
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(status.label, style: const TextStyle(color: Colors.white)),
                ],
              ),
            )).toList(),
            onChanged: (value) => setState(() => _selectedStatus = value!),
            style: const TextStyle(color: Colors.white),
            dropdownColor: Colors.black.withValues(alpha: 0.8),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _updateStatus,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black87,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Update Status', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}