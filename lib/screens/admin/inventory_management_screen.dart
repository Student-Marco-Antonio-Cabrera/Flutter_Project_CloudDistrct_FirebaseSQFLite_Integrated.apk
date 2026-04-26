import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/product.dart';
import '../../providers/inventory_provider.dart';
import '../../widgets/gradient_scaffold.dart';
import '../../widgets/vape_shop_logo_image.dart';

enum _SortMode { name, stockAsc, stockDesc, price }

class InventoryManagementScreen extends StatefulWidget {
  const InventoryManagementScreen({super.key});
  static const String routeName = '/admin/inventory';

  @override
  State<InventoryManagementScreen> createState() =>
      _InventoryManagementScreenState();
}

class _InventoryManagementScreenState extends State<InventoryManagementScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _SortMode _sort = _SortMode.name;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Product> _applyFilters(List<Product> source) {
    final query = _searchCtrl.text.trim().toLowerCase();
    var list = query.isEmpty
        ? List<Product>.from(source)
        : source
            .where((p) => p.name.toLowerCase().contains(query))
            .toList();
    switch (_sort) {
      case _SortMode.name:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case _SortMode.stockAsc:
        list.sort((a, b) => (a.stock ?? 0).compareTo(b.stock ?? 0));
        break;
      case _SortMode.stockDesc:
        list.sort((a, b) => (b.stock ?? 0).compareTo(a.stock ?? 0));
        break;
      case _SortMode.price:
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
    }
    return list;
  }

  Future<void> _showEditStockDialog(Product product) async {
    final inventory = context.read<InventoryProvider>();
    final current = product.stock ?? 0;
    final absCtrl = TextEditingController(text: '$current');
    final deltaCtrl = TextEditingController(text: '0');
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Edit Stock · ${product.name}'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Current stock: $current',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: absCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Set exact stock',
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                    helperText: 'Absolute value (>= 0)',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final n = int.tryParse(v.trim());
                    if (n == null) return 'Must be a whole number';
                    if (n < 0) return 'Cannot be negative';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: deltaCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Adjust by (+/-)',
                    prefixIcon: Icon(Icons.sync_alt),
                    helperText: 'Use negative to subtract',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final n = int.tryParse(v.trim());
                    if (n == null) return 'Must be a whole number';
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.pop(dialogContext);
                final absText = absCtrl.text.trim();
                final deltaText = deltaCtrl.text.trim();
                try {
                  if (deltaText.isNotEmpty && deltaText != '0') {
                    final delta = int.parse(deltaText);
                    final next = await inventory.adjustStock(
                      product.id,
                      delta,
                    );
                    if (!mounted) return;
                    _showSnack('Stock updated to $next');
                  } else if (absText.isNotEmpty) {
                    final newStock = int.parse(absText);
                    if (newStock != current) {
                      await inventory.updateStock(product.id, newStock);
                      if (!mounted) return;
                      _showSnack('Stock set to $newStock');
                    }
                  }
                } catch (e) {
                  if (!mounted) return;
                  _showSnack('Failed: $e', isError: true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red.shade700 : null,
        ),
      );
  }

  Color _stockColor(int? stock) {
    if (stock == null) return Colors.white54;
    if (stock <= 0) return Colors.redAccent.shade200;
    if (stock < 10) return Colors.orangeAccent.shade200;
    return Colors.greenAccent.shade200;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<InventoryProvider, InventoryState>(
      builder: (context, state) {
        final products = _applyFilters(state.products);
        final totalUnits = state.products.fold<int>(
          0,
          (sum, p) => sum + (p.stock ?? 0),
        );
        final lowStock = state.products
            .where((p) => (p.stock ?? 0) > 0 && (p.stock ?? 0) < 10)
            .length;
        final outOfStock =
            state.products.where((p) => (p.stock ?? 0) <= 0).length;

        return GradientScaffold(
          appBar: AppBar(
            leadingWidth: 130,
            title: const Text('Inventory'),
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
              PopupMenuButton<_SortMode>(
                icon: const Icon(Icons.sort),
                onSelected: (mode) => setState(() => _sort = mode),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _SortMode.name,
                    child: Text('Sort by name'),
                  ),
                  PopupMenuItem(
                    value: _SortMode.stockAsc,
                    child: Text('Stock: low → high'),
                  ),
                  PopupMenuItem(
                    value: _SortMode.stockDesc,
                    child: Text('Stock: high → low'),
                  ),
                  PopupMenuItem(
                    value: _SortMode.price,
                    child: Text('Sort by price'),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStat(
                          label: 'Products',
                          value: '${state.products.length}',
                          color: Colors.blueAccent.shade100,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          label: 'Units',
                          value: '$totalUnits',
                          color: Colors.greenAccent.shade100,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          label: 'Low',
                          value: '$lowStock',
                          color: Colors.orangeAccent.shade100,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          label: 'Out',
                          value: '$outOfStock',
                          color: Colors.redAccent.shade100,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Search products...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Colors.white70,
                      ),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(
                                Icons.clear,
                                color: Colors.white70,
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: state.isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          )
                        : products.isEmpty
                            ? Center(
                                child: Text(
                                  state.error ?? 'No products found',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: () =>
                                    context.read<InventoryProvider>().refresh(),
                                child: ListView.separated(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  itemCount: products.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    final p = products[index];
                                    return _InventoryTile(
                                      product: p,
                                      stockColor: _stockColor(p.stock),
                                      onEdit: () => _showEditStockDialog(p),
                                    );
                                  },
                                ),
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
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _InventoryTile extends StatelessWidget {
  const _InventoryTile({
    required this.product,
    required this.stockColor,
    required this.onEdit,
  });

  final Product product;
  final Color stockColor;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final stock = product.stock ?? 0;
    final stockLabel = product.stock == null
        ? 'N/A'
        : stock <= 0
            ? 'Out of stock'
            : '$stock units';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 60,
              height: 60,
              color: Colors.white.withValues(alpha: 0.12),
              child: product.imageUrl.isNotEmpty
                  ? Image.asset(
                      product.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.inventory_2_outlined,
                        color: Colors.white54,
                      ),
                    )
                  : const Icon(
                      Icons.inventory_2_outlined,
                      color: Colors.white54,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '₱${product.price.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: stockColor.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: stockColor.withValues(alpha: 0.6),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    stockLabel,
                    style: TextStyle(
                      color: stockColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.tonalIcon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('Edit'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 40),
            ),
          ),
        ],
      ),
    );
  }
}
