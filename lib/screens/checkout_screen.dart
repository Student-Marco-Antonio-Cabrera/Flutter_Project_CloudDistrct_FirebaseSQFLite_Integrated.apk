import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';                     // ← NEW
import '../models/cart_item.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/inventory_provider.dart';
import '../providers/order_provider.dart';
import '../providers/user_profile_provider.dart';
import '../services/connectivity_service.dart';
import '../services/promo_service.dart';
import '../services/location_service.dart';
import '../utils/app_error_handler.dart';
import '../utils/validators.dart';
import '../widgets/gradient_scaffold.dart';
import '../screens/login_screen.dart';
import '../screens/thank_you_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  static const String routeName = '/checkout';

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _deliveryAddressController = TextEditingController();
  final _orderNotesController = TextEditingController();
  final _promoController = TextEditingController();

  String _selectedPaymentMethod = 'cod';
  String _selectedShippingMethod = 'standard';
  bool _agreeToTerms = false;
  bool _isCheckingStock = false;
  String? _stockError;

  PromoResult? _appliedPromo;
  bool _promoLoading = false;
  bool _fetchingLocation = false;

  static const List<Map<String, dynamic>> _shippingMethods = [
    {'id': 'standard', 'label': 'Standard Delivery (₱79)', 'fee': 79.0},
    {'id': 'express', 'label': 'Express Delivery (₱129)', 'fee': 129.0},
  ];

  ConnectivityService get _connectivity => ConnectivityService();

  double get _shippingFee {
    final method =
        _shippingMethods.firstWhere((m) => m['id'] == _selectedShippingMethod);
    return method['fee'] as double;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final profile = context.read<UserProfileProvider>();
      _nameController.text = profile.displayName ?? '';
      _phoneController.text = profile.phone ?? '';
      _emailController.text = context.read<AuthProvider>().user?.email ?? '';
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _postalCodeController.dispose();
    _deliveryAddressController.dispose();
    _orderNotesController.dispose();
    _promoController.dispose();
    super.dispose();
  }

  // ── Geolocation helper ────────────────────────────────────────────
  Future<void> _fetchLocation() async {
    setState(() => _fetchingLocation = true);
    try {
      final address = await LocationService().getCurrentAddress();
      if (!mounted) return;
      if (address != null) {
        _deliveryAddressController.text = address;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location set!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Could not get location. Enable GPS and permissions.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Location error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _fetchingLocation = false);
    }
  }

  // ── Promo logic ────────────────────────────────────────────────────
  void _applyPromo() {
    setState(() => _promoLoading = true);
    final result = PromoService.validate(_promoController.text);
    setState(() {
      _promoLoading = false;
      if (result.isValid) {
        _appliedPromo = result;
      } else {
        _appliedPromo = null;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.isValid ? Colors.green[700] : Colors.red[700],
      ),
    );
  }

  void _removePromo() {
    setState(() {
      _appliedPromo = null;
      _promoController.clear();
    });
  }

  double _computeDiscount(double subtotal, double shippingFee) =>
      _appliedPromo?.computeDiscount(
        subtotal: subtotal,
        shippingFee: shippingFee,
      ) ??
      0.0;

  // ── Stock validation ───────────────────────────────────────────────
  Future<bool> _validateStock() async {
    final cart = context.read<CartProvider>();
    final inventory = context.read<InventoryProvider>();
    if (cart.items.isEmpty) return true;
    if (!mounted) return false;
    setState(() {
      _isCheckingStock = true;
      _stockError = null;
    });
    try {
      for (final item in cart.items) {
        final product = inventory.findById(item.productId);
        if (product == null ||
            product.stock == null ||
            item.quantity > product.stock!) {
          _stockError =
              'Insufficient stock for ${item.productName}. Max: ${product?.stock ?? 0}';
          return false;
        }
      }
      return true;
    } finally {
      if (mounted) setState(() => _isCheckingStock = false);
    }
  }

  // ── Place order (no PayMongo, just save) ─────────────────────────
  Future<void> _placeOrder() async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    final orders = context.read<OrderProvider>();

    if (cart.items.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Cart is empty')));
      return;
    }
    if (!auth.isLoggedIn) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Please log in to place an order')));
      navigator.pushNamed(LoginScreen.routeName);
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (!_agreeToTerms) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Please agree to terms and policies')));
      return;
    }
    final stockOK = await _validateStock();
    if (!mounted) return;
    if (!stockOK) {
      messenger
          .showSnackBar(SnackBar(content: Text(_stockError ?? 'Stock error')));
      return;
    }
    final isConnected = await _connectivity.requireOnline(
      context: context,
      errorTitle: 'No Internet Connection',
      errorMessage: 'You need an internet connection to place an order.',
    );
    if (!isConnected) return;

    try {
      final subtotal = cart.total;
      final shippingFee = _shippingFee;
      final discount = _computeDiscount(subtotal, shippingFee);
      final total = (subtotal + shippingFee - discount)
          .clamp(0, double.infinity)
          .toDouble();

      final order = await orders.placeOrder(
        customerEmail: _emailController.text.trim(),
        customerPhone: _phoneController.text.trim(),
        items: cart.items,
        subtotal: subtotal,
        shippingFee: shippingFee,
        discount: discount,
        total: total,
        paymentMethod: _selectedPaymentMethod,
        shippingMethod: _selectedShippingMethod,
        deliveryAddress: _deliveryAddressController.text.trim(),
        notes: _orderNotesController.text.trim().isNotEmpty
            ? _orderNotesController.text.trim()
            : null,
      );
      await cart.clear();

      if (!mounted) return;
      navigator.pushReplacementNamed(
          ThankYouScreen.routeName, arguments: order.id);
    } catch (e) {
      if (!mounted) return;
      AppErrorHandler.showErrorSnackBar(context, e);
    }
  }

  // ── QR Data (change these to your real payment details) ──────────
  String get _qrData {
    if (_selectedPaymentMethod == 'gcash') {
      // Replace with your GCash QR code content (e.g., account number)
      return 'GCASH:09120527931:Cloud District';
    } else if (_selectedPaymentMethod == 'maya') {
      // Replace with your Maya QR code content
      return 'MAYA:09120527931:Cloud District';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CartProvider, int>(
      builder: (context, _) {
        final cart = context.read<CartProvider>();
        final subtotal = cart.total;
        final shippingFee = _shippingFee;
        final discount = _computeDiscount(subtotal, shippingFee);
        final total = (subtotal + shippingFee - discount)
            .clamp(0, double.infinity)
            .toDouble();

        return GradientScaffold(
          appBar: AppBar(
            title: const Text('Checkout'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: SafeArea(
            child: cart.items.isEmpty
                ? const _EmptyCheckout()
                : Form(
                    key: _formKey,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _CartSummary(items: cart.items, total: subtotal),
                        const SizedBox(height: 20),
                        _ShippingPaymentSection(
                          selectedShippingMethod: _selectedShippingMethod,
                          onShippingChanged: (id) =>
                              setState(() => _selectedShippingMethod = id),
                          selectedPaymentMethod: _selectedPaymentMethod,
                          onPaymentChanged: (id) =>
                              setState(() => _selectedPaymentMethod = id),
                        ),
                        const SizedBox(height: 20),

                        // ── QR Code Section (NEW) ─────────────────
                        if (_selectedPaymentMethod == 'gcash' ||
                            _selectedPaymentMethod == 'maya')
                          _PaymentQRCode(
                            paymentMethod: _selectedPaymentMethod,
                            qrData: _qrData,
                          ),
                        const SizedBox(height: 20),

                        _PromoCodeCard(
                          controller: _promoController,
                          appliedPromo: _appliedPromo,
                          isLoading: _promoLoading,
                          discount: discount,
                          onApply: _applyPromo,
                          onRemove: _removePromo,
                        ),
                        const SizedBox(height: 20),
                        _AddressForm(
                          nameController: _nameController,
                          phoneController: _phoneController,
                          emailController: _emailController,
                          postalCodeController: _postalCodeController,
                          addressController: _deliveryAddressController,
                          onLocationTap: _fetchLocation,
                          isFetchingLocation: _fetchingLocation,
                        ),
                        if (_stockError != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.warning,
                                    color: Colors.red, size: 20),
                                const SizedBox(width: 8),
                                Expanded(child: Text(_stockError!)),
                              ],
                            ),
                          ),
                        ],
                        if (_isCheckingStock) ...[
                          const SizedBox(height: 12),
                          const Center(child: CircularProgressIndicator()),
                        ],
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _orderNotesController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Order notes (optional)',
                            prefixIcon: Icon(Icons.note_outlined),
                            hintText: 'Any special instructions?',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 20),
                        CheckboxListTile(
                          title: const Text('I agree to terms and conditions'),
                          value: _agreeToTerms,
                          onChanged: (value) =>
                              setState(() => _agreeToTerms = value ?? false),
                          activeColor: Colors.white,
                          checkColor: Colors.black87,
                          contentPadding: EdgeInsets.zero,
                        ),
                        const SizedBox(height: 20),
                        _PriceBreakdown(
                          subtotal: subtotal,
                          shippingFee: shippingFee,
                          discount: discount,
                          total: total,
                          promoLabel: _appliedPromo != null
                              ? '${_promoController.text.trim().toUpperCase()} applied'
                              : null,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: _placeOrder,
                            icon: const Icon(Icons.lock_outline),
                            label: Text(
                                'Place Order (₱${total.toStringAsFixed(0)})'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black87,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 2,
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

// ── QR Code Widget (NEW) ─────────────────────────────────────────────
class _PaymentQRCode extends StatelessWidget {
  const _PaymentQRCode({
    required this.paymentMethod,
    required this.qrData,
  });
  final String paymentMethod;
  final String qrData;

  @override
  Widget build(BuildContext context) {
    final label = paymentMethod == 'gcash' ? 'GCash' : 'Maya';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              'Scan with $label',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blueGrey.shade300),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(12),
              child: QrImageView(
                data: qrData,
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Amount to pay: see total above',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Promo Code Card ────────────────────────────────────────────────────────────
class _PromoCodeCard extends StatelessWidget {
  const _PromoCodeCard({
    required this.controller,
    required this.appliedPromo,
    required this.isLoading,
    required this.discount,
    required this.onApply,
    required this.onRemove,
  });
  final TextEditingController controller;
  final PromoResult? appliedPromo;
  final bool isLoading;
  final double discount;
  final VoidCallback onApply;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isApplied = appliedPromo != null && appliedPromo!.isValid;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.local_offer_outlined),
                SizedBox(width: 8),
                Text('Promo Code',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 12),
            if (!isApplied)
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: controller,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        hintText: 'Enter promo code',
                        prefixIcon: Icon(Icons.discount_outlined),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: isLoading ? null : onApply,
                      child: isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Apply'),
                    ),
                  ),
                ],
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline,
                        color: Colors.green, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        appliedPromo!.message,
                        style: const TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: onRemove,
                      style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(horizontal: 8)),
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              ),
            if (isApplied && discount > 0) ...[
              const SizedBox(height: 6),
              Text(
                'You save ₱${discount.toStringAsFixed(0)}!',
                style: const TextStyle(
                    color: Colors.green, fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Empty Checkout ─────────────────────────────────────────────────────────────
class _EmptyCheckout extends StatelessWidget {
  const _EmptyCheckout();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shopping_cart_outlined,
              size: 80, color: Colors.white54),
          const SizedBox(height: 16),
          const Text('No items in cart',
              style: TextStyle(color: Colors.white, fontSize: 18)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continue Shopping'),
          ),
        ],
      ),
    );
  }
}

// ── Cart Summary ───────────────────────────────────────────────────────────────
class _CartSummary extends StatelessWidget {
  const _CartSummary({required this.items, required this.total});
  final List<CartItem> items;
  final double total;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ...items.take(3).map((item) => ListTile(
                  title: Text(item.productName),
                  subtitle: Text('Qty ${item.quantity} • ${item.flavor}'),
                  trailing: Text(
                      '₱${(item.unitPrice * item.quantity).toStringAsFixed(0)}'),
                )),
            if (items.length > 3) ...[
              Text('${items.length - 3} more items'),
              const Divider(),
            ],
            ListTile(
              title: const Text('Subtotal',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              trailing: Text('₱${total.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shipping & Payment ─────────────────────────────────────────────────────────
class _ShippingPaymentSection extends StatelessWidget {
  const _ShippingPaymentSection({
    required this.selectedShippingMethod,
    required this.onShippingChanged,
    required this.selectedPaymentMethod,
    required this.onPaymentChanged,
  });
  final String selectedShippingMethod;
  final ValueChanged<String> onShippingChanged;
  final String selectedPaymentMethod;
  final ValueChanged<String> onPaymentChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.local_shipping),
              title: const Text('Shipping Method'),
              trailing: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedShippingMethod,
                  items: const [
                    DropdownMenuItem(
                        value: 'standard', child: Text('Standard (₱79)')),
                    DropdownMenuItem(
                        value: 'express', child: Text('Express (₱129)')),
                  ],
                  onChanged: (value) =>
                      value != null ? onShippingChanged(value) : null,
                ),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.payment),
              title: const Text('Payment Method'),
              trailing: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedPaymentMethod,
                  items: const [
                    DropdownMenuItem(
                        value: 'cod', child: Text('Cash on Delivery')),
                    DropdownMenuItem(value: 'gcash', child: Text('GCash')),
                    DropdownMenuItem(value: 'maya', child: Text('Maya')),
                    // Remove card option if you want only these two
                    DropdownMenuItem(
                        value: 'card', child: Text('Credit / Debit Card')),
                  ],
                  onChanged: (value) =>
                      value != null ? onPaymentChanged(value) : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Address Form (with location button) ────────────────────────────────────
class _AddressForm extends StatelessWidget {
  const _AddressForm({
    required this.nameController,
    required this.phoneController,
    required this.emailController,
    required this.postalCodeController,
    required this.addressController,
    this.onLocationTap,
    this.isFetchingLocation = false,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController emailController;
  final TextEditingController postalCodeController;
  final TextEditingController addressController;
  final VoidCallback? onLocationTap;
  final bool isFetchingLocation;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextFormField(
              controller: nameController,
              decoration: const InputDecoration(
                  labelText: 'Full Name *', prefixIcon: Icon(Icons.person)),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: phoneController,
              decoration: const InputDecoration(
                  labelText: 'Phone *', prefixIcon: Icon(Icons.phone)),
              validator: Validators.validatePHPhone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: emailController,
              decoration: const InputDecoration(
                  labelText: 'Email *', prefixIcon: Icon(Icons.email)),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: postalCodeController,
              decoration: const InputDecoration(
                  labelText: 'Postal Code',
                  prefixIcon: Icon(Icons.local_post_office)),
              keyboardType: const TextInputType.numberWithOptions(),
              validator: Validators.validatePHPostalCode,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: addressController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Delivery Address *',
                prefixIcon: const Icon(Icons.location_on),
                alignLabelWithHint: true,
                suffixIcon: onLocationTap != null
                    ? IconButton(
                        icon: isFetchingLocation
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location),
                        onPressed: isFetchingLocation ? null : onLocationTap,
                        tooltip: 'Use current location',
                      )
                    : null,
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Price Breakdown ────────────────────────────────────────────────────────────
class _PriceBreakdown extends StatelessWidget {
  const _PriceBreakdown({
    required this.subtotal,
    required this.shippingFee,
    required this.discount,
    required this.total,
    this.promoLabel,
  });
  final double subtotal;
  final double shippingFee;
  final double discount;
  final double total;
  final String? promoLabel;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _Row('Subtotal', '₱${subtotal.toStringAsFixed(0)}'),
            _Row('Shipping', '₱${shippingFee.toStringAsFixed(0)}'),
            if (discount > 0)
              _Row(
                promoLabel ?? 'Discount',
                '-₱${discount.toStringAsFixed(0)}',
                valueColor: Colors.green,
              ),
            const Divider(),
            _Row(
              'Total',
              '₱${total.toStringAsFixed(0)}',
              bold: true,
              fontSize: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value,
      {this.bold = false, this.fontSize = 14, this.valueColor});
  final String label;
  final String value;
  final bool bold;
  final double fontSize;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
        fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        fontSize: fontSize);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style.copyWith(color: valueColor)),
        ],
      ),
    );
  }
}