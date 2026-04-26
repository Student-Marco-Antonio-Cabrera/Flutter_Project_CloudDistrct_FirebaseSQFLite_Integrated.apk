import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/products.dart' as data;
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/product_card.dart';
import 'cart_screen.dart';
import 'profile_screen.dart';

// ── Search & Filter ─────────────────────────────────────────────────────────
enum _SortOption { nameAZ, priceLow, priceHigh, stockHigh }

extension _SortLabel on _SortOption {
  String get label {
    switch (this) {
      case _SortOption.nameAZ:
        return 'Name A–Z';
      case _SortOption.priceLow:
        return 'Price: Low to High';
      case _SortOption.priceHigh:
        return 'Price: High to Low';
      case _SortOption.stockHigh:
        return 'Most Available';
    }
  }
}

class BuyScreen extends StatefulWidget {
  const BuyScreen({super.key});
  static const String routeName = '/buy';

  @override
  State<BuyScreen> createState() => _BuyScreenState();
}

class _BuyScreenState extends State<BuyScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedFlavor;
  double? _maxPrice;
  _SortOption _sortOption = _SortOption.nameAZ;
  bool _showInStockOnly = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> _allFlavors(List<Product> products) {
    final set = <String>{};
    for (final p in products) {
      set.addAll(p.flavors);
    }
    return set.toList()..sort();
  }

  List<Product> _applyFilters(List<Product> products) {
    var filtered = products.where((p) {
      if (_query.isNotEmpty && !p.name.toLowerCase().contains(_query)) return false;
      if (_selectedFlavor != null && !p.flavors.contains(_selectedFlavor)) return false;
      if (_maxPrice != null && p.price > _maxPrice!) return false;
      if (_showInStockOnly && (p.stock == null || p.stock! <= 0)) return false;
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortOption) {
        case _SortOption.nameAZ:
          return a.name.compareTo(b.name);
        case _SortOption.priceLow:
          return a.price.compareTo(b.price);
        case _SortOption.priceHigh:
          return b.price.compareTo(a.price);
        case _SortOption.stockHigh:
          return (b.stock ?? 0).compareTo(a.stock ?? 0);
      }
    });
    return filtered;
  }

  int get _activeFilterCount {
    int count = 0;
    if (_selectedFlavor != null) count++;
    if (_maxPrice != null) count++;
    if (_sortOption != _SortOption.nameAZ) count++;
    if (_showInStockOnly) count++;
    return count;
  }

  void _openFilterSheet(List<Product> products) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _FilterSheet(
        allFlavors: _allFlavors(products),
        selectedFlavor: _selectedFlavor,
        maxPrice: _maxPrice,
        sortOption: _sortOption,
        showInStockOnly: _showInStockOnly,
        onApply: ({
          required String? flavor,
          required double? maxPrice,
          required _SortOption sort,
          required bool inStockOnly,
        }) {
          setState(() {
            _selectedFlavor = flavor;
            _maxPrice = maxPrice;
            _sortOption = sort;
            _showInStockOnly = inStockOnly;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final allProducts = data.mockProducts;
    final filteredProducts = _applyFilters(allProducts);

    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Shop'),
        actions: [
          // Account button
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () =>
                Navigator.pushNamed(context, ProfileScreen.routeName),
            tooltip: 'Account',
          ),
          // Cart button
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart_outlined),
                onPressed: () =>
                    Navigator.pushNamed(context, CartScreen.routeName),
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
            // Search + Filter bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search products…',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.15),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Stack(
                    children: [
                      IconButton.filledTonal(
                        icon: const Icon(Icons.tune),
                        tooltip: 'Filter & Sort',
                        onPressed: () => _openFilterSheet(allProducts),
                      ),
                      if (_activeFilterCount > 0)
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: const BoxDecoration(
                                color: Colors.red, shape: BoxShape.circle),
                            child: Text(
                              '$_activeFilterCount',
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
            ),
            // Active filter chips
            if (_activeFilterCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (_selectedFlavor != null)
                        _FilterChip(
                            label: _selectedFlavor!,
                            onRemove: () =>
                                setState(() => _selectedFlavor = null)),
                      if (_maxPrice != null)
                        _FilterChip(
                            label: 'Max ₱${_maxPrice!.toStringAsFixed(0)}',
                            onRemove: () => setState(() => _maxPrice = null)),
                      if (_sortOption != _SortOption.nameAZ)
                        _FilterChip(
                            label: _sortOption.label,
                            onRemove: () =>
                                setState(() => _sortOption = _SortOption.nameAZ)),
                      if (_showInStockOnly)
                        _FilterChip(
                            label: 'In Stock',
                            onRemove: () =>
                                setState(() => _showInStockOnly = false)),
                      TextButton(
                        onPressed: () => setState(() {
                          _selectedFlavor = null;
                          _maxPrice = null;
                          _sortOption = _SortOption.nameAZ;
                          _showInStockOnly = false;
                        }),
                        child: const Text('Clear all',
                            style: TextStyle(color: Colors.white70)),
                      ),
                    ],
                  ),
                ),
              ),
            // Results count
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  filteredProducts.isEmpty
                      ? 'No products found'
                      : '${filteredProducts.length} product${filteredProducts.length == 1 ? '' : 's'}',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 12),
                ),
              ),
            ),
            // Product grid
            Expanded(
              child: filteredProducts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.search_off,
                              color: Colors.white54, size: 56),
                          const SizedBox(height: 12),
                          Text(
                            'No products match your search.',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7)),
                          ),
                          TextButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _query = '';
                                _selectedFlavor = null;
                                _maxPrice = null;
                                _sortOption = _SortOption.nameAZ;
                                _showInStockOnly = false;
                              });
                            },
                            child: const Text('Clear filters',
                                style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.58,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: filteredProducts.length,
                      itemBuilder: (context, index) {
                        final product = filteredProducts[index];
                        return ProductCard(
                          product: product,
                          onAddToCart: (item) =>
                              context.read<CartProvider>().addItem(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Filter bottom sheet ────────────────────────────────────────────────────────
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.allFlavors,
    required this.selectedFlavor,
    required this.maxPrice,
    required this.sortOption,
    required this.showInStockOnly,
    required this.onApply,
  });
  final List<String> allFlavors;
  final String? selectedFlavor;
  final double? maxPrice;
  final _SortOption sortOption;
  final bool showInStockOnly;
  final void Function({
    required String? flavor,
    required double? maxPrice,
    required _SortOption sort,
    required bool inStockOnly,
  }) onApply;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _flavor;
  late double? _maxPrice;
  late _SortOption _sort;
  late bool _inStockOnly;
  late double _priceSlider;
  static const double _sliderMax = 1000;

  @override
  void initState() {
    super.initState();
    _flavor = widget.selectedFlavor;
    _maxPrice = widget.maxPrice;
    _sort = widget.sortOption;
    _inStockOnly = widget.showInStockOnly;
    _priceSlider = widget.maxPrice ?? _sliderMax;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Filter & Sort',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            const Text('Sort by',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _SortOption.values.map((option) {
                return ChoiceChip(
                  label: Text(option.label),
                  selected: _sort == option,
                  onSelected: (_) => setState(() => _sort = option),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            if (widget.allFlavors.isNotEmpty) ...[
              const Text('Flavor',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _flavor,                          // ← fixed
                hint: const Text('All flavors'),
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All flavors')),
                  ...widget.allFlavors.map(
                      (f) => DropdownMenuItem(value: f, child: Text(f))),
                ],
                onChanged: (v) => setState(() => _flavor = v),
              ),
              const SizedBox(height: 20),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Max Price',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                Text('₱${_priceSlider.toStringAsFixed(0)}'),
              ],
            ),
            Slider(
              value: _priceSlider,
              min: 100,
              max: _sliderMax,
              divisions: 18,
              label: '₱${_priceSlider.toStringAsFixed(0)}',
              onChanged: (v) => setState(() {
                _priceSlider = v;
                _maxPrice = v < _sliderMax ? v : null;
              }),
            ),
            if (_maxPrice != null)
              Text('Showing products up to ₱${_maxPrice!.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('In stock only'),
              value: _inStockOnly,
              onChanged: (v) => setState(() => _inStockOnly = v),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _flavor = null;
                        _maxPrice = null;
                        _sort = _SortOption.nameAZ;
                        _inStockOnly = false;
                        _priceSlider = _sliderMax;
                      });
                    },
                    child: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      widget.onApply(
                        flavor: _flavor,
                        maxPrice: _maxPrice,
                        sort: _sort,
                        inStockOnly: _inStockOnly,
                      );
                      Navigator.pop(context);
                    },
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.onRemove});
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Chip(
        label: Text(label,
            style: const TextStyle(fontSize: 12, color: Colors.white)),
        backgroundColor: Colors.white.withValues(alpha: 0.2),
        deleteIcon: const Icon(Icons.close, size: 14, color: Colors.white70),
        onDeleted: onRemove,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
      ),
    );
  }
}