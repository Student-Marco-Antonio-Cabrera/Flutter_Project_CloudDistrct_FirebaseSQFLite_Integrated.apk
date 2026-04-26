import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/products.dart';
import '../models/cart_item.dart';
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/inventory_provider.dart';
import '../utils/app_error_handler.dart';
import '../utils/constants.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/product_reviews_section.dart'; // ← NEW

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key});
  static const String routeName = '/product-details';

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  int _quantity = 1;
  String? _selectedFlavor;
  bool _isAdding = false;
  bool _isSavingStock = false;

  @override
  Widget build(BuildContext context) {
    final String? productId =
        ModalRoute.of(context)?.settings.arguments as String?;
    final inventory = context.watch<InventoryProvider>();
    final product = productId != null
        ? inventory.findById(productId) ?? getProductById(productId)
        : null;

    if (product == null) {
      return GradientScaffold(
        appBar: AppBar(title: const Text('Product Details')),
        body: const SafeArea(
          child: Center(
            child: Text('Product not found',
                style: TextStyle(color: Colors.white)),
          ),
        ),
      );
    }

    if (_selectedFlavor == null && product.flavors.isNotEmpty) {
      _selectedFlavor = product.flavors.first;
    }

    final cart = context.watch<CartProvider>();
    final auth = context.watch<AuthProvider>();
    final isOutOfStock = product.stock == 0;
    final maxQty =
        (product.stock ?? kMaxCartQuantityPerItem).clamp(1, kMaxCartQuantityPerItem);

    if (_quantity > maxQty) _quantity = maxQty;

    Future<void> addToCart() async {
      if (_isAdding || isOutOfStock) return;
      final messenger = ScaffoldMessenger.of(context);
      setState(() => _isAdding = true);
      try {
        final cartItem = CartItem(
          productId: product.id,
          productName: product.name,
          unitPrice: product.price,
          quantity: _quantity,
          flavor: _selectedFlavor ?? '',
          imagePath: product.imageUrl,
        );
        await context.read<CartProvider>().addItem(cartItem);
        if (!mounted) return;
        messenger.showSnackBar(SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                  child: Text('Added $_quantity × ${product.name} to cart')),
            ],
          ),
          action: SnackBarAction(
            label: 'View Cart',
            textColor: Colors.white,
            onPressed: () => Navigator.pushNamed(context, '/cart'),
          ),
        ));
      } catch (e) {
        if (mounted) {
          messenger.showSnackBar(SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 10),
                Text(AppErrorHandler.formatError(e)),
              ],
            ),
            backgroundColor: Colors.red[700]!,
          ));
        }
      } finally {
        if (mounted) setState(() => _isAdding = false);
      }
    }

    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart_outlined),
                onPressed: () => Navigator.pushNamed(context, '/cart'),
              ),
              if (cart.itemCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                        color: Colors.red, shape: BoxShape.circle),
                    constraints:
                        const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '${cart.itemCount}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                children: [
                  // Product image
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      height: 250,
                      color: Colors.white12,
                      child: product.imageUrl.isNotEmpty
                          ? Image.asset(
                              product.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(Icons.broken_image_outlined,
                                      color: Colors.white54, size: 64),
                            )
                          : const Icon(Icons.local_mall_outlined,
                              color: Colors.white54, size: 64),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Name + price
                  Text(product.name,
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text('₱${product.price.toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center),

                  if (product.stock != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Stock: ${product.stock}',
                      style: TextStyle(
                        color: product.stock! > 5 ? Colors.green : Colors.orange,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Description
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(product.description,
                        style:
                            const TextStyle(fontSize: 16, height: 1.5)),
                  ),

                  // Flavors
                  if (product.flavors.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text('Flavors',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: product.flavors
                            .map((flavor) => ChoiceChip(
                                  label: Text(flavor),
                                  selected: _selectedFlavor == flavor,
                                  onSelected: (selected) =>
                                      setState(() => _selectedFlavor = flavor),
                                ))
                            .toList(),
                      ),
                    ),
                  ],

                  // Quantity selector
                  const SizedBox(height: 24),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Quantity',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        IconButton.filledTonal(
                          onPressed: _quantity > 1 && !isOutOfStock
                              ? () => setState(() =>
                                  _quantity = (_quantity - 1).clamp(1, maxQty))
                              : null,
                          icon: const Icon(Icons.remove),
                        ),
                        Expanded(
                          child: Text(
                            '$_quantity',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton.filledTonal(
                          onPressed: !isOutOfStock && _quantity < maxQty
                              ? () => setState(() =>
                                  _quantity = (_quantity + 1).clamp(1, maxQty))
                              : null,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                  ),

                  // Admin stock editor
                  const SizedBox(height: 24),
                  _AdminStockEditor(
                    product: product,
                    isSaving: _isSavingStock,
                    onSave: (newStock) async {
                      if (!mounted) return;
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() => _isSavingStock = true);
                      try {
                        await context
                            .read<InventoryProvider>()
                            .updateStock(product.id, newStock);
                        messenger.showSnackBar(
                            const SnackBar(content: Text('Stock updated')));
                      } catch (e) {
                        messenger.showSnackBar(
                            SnackBar(content: Text('Failed: $e')));
                      } finally {
                        setState(() => _isSavingStock = false);
                      }
                    },
                  ),

                  // ── Reviews Section ────────────────────────────────
                  ProductReviewsSection(
                    productId: product.id,
                    currentUserId: auth.user?.id,
                    currentUserName:
                        auth.user?.displayName ?? 'Anonymous',
                    currentUserPhotoUrl: auth.user?.profileImagePath,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),

            // Add to cart button
            Container(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: (_isAdding || isOutOfStock) ? null : addToCart,
                style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 56)),
                icon: _isAdding
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child:
                            CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_shopping_cart),
                label:
                    Text(isOutOfStock ? 'Out of Stock' : 'Add to Cart'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminStockEditor extends StatefulWidget {
  const _AdminStockEditor({
    required this.product,
    required this.isSaving,
    required this.onSave,
  });

  final Product product;
  final bool isSaving;
  final ValueChanged<int> onSave;

  @override
  State<_AdminStockEditor> createState() => _AdminStockEditorState();
}

class _AdminStockEditorState extends State<_AdminStockEditor> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: '${widget.product.stock ?? 0}');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!(auth.user?.isAdminOrSeller ?? false)) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.inventory_2, color: Colors.white70),
                SizedBox(width: 8),
                Text('Stock Control',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Stock Quantity',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: widget.isSaving
                      ? null
                      : () {
                          final stock =
                              int.tryParse(_controller.text.trim());
                          if (stock != null && stock >= 0) {
                            widget.onSave(stock);
                          }
                        },
                  icon: widget.isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save),
                  label: Text(widget.isSaving ? 'Saving...' : 'Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}