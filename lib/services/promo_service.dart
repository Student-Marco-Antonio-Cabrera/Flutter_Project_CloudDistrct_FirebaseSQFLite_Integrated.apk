/// Promo code validation service for Cloud District vape shop.
/// Add or remove codes in [_promoCodes] — no other file needs to change.
library;

class PromoResult {
  const PromoResult({
    required this.isValid,
    required this.discountType,
    required this.discountValue,
    this.message = '',
  });

  /// Percentage off subtotal (0–100).
  factory PromoResult.percentage(double percent, String code) => PromoResult(
        isValid: true,
        discountType: PromoDiscountType.percentage,
        discountValue: percent,
        message: '${percent.toStringAsFixed(0)}% off applied — $code',
      );

  /// Fixed amount off.
  factory PromoResult.fixed(double amount, String code) => PromoResult(
        isValid: true,
        discountType: PromoDiscountType.fixed,
        discountValue: amount,
        message: '₱${amount.toStringAsFixed(0)} off applied — $code',
      );

  /// Free shipping (discounts the shipping fee entirely).
  factory PromoResult.freeShipping(String code) => PromoResult(
        isValid: true,
        discountType: PromoDiscountType.freeShipping,
        discountValue: 0,
        message: 'Free shipping applied — $code',
      );

  /// Invalid / unknown code.
  factory PromoResult.invalid() => const PromoResult(
        isValid: false,
        discountType: PromoDiscountType.none,
        discountValue: 0,
        message: 'Invalid or expired promo code.',
      );

  final bool isValid;
  final PromoDiscountType discountType;
  final double discountValue; // percent or fixed ₱ amount
  final String message;

  /// Calculates the peso discount given subtotal and shipping fee.
  double computeDiscount({
    required double subtotal,
    required double shippingFee,
  }) {
    switch (discountType) {
      case PromoDiscountType.percentage:
        return subtotal * (discountValue / 100);
      case PromoDiscountType.fixed:
        return discountValue.clamp(0, subtotal + shippingFee);
      case PromoDiscountType.freeShipping:
        return shippingFee;
      case PromoDiscountType.none:
        return 0;
    }
  }
}

enum PromoDiscountType { percentage, fixed, freeShipping, none }

class PromoService {
  PromoService._();

  /// ── Add / edit promo codes here ────────────────────────────────────────────
  /// Key = code (stored UPPERCASE), Value = factory that builds the result.
  static final Map<String, PromoResult Function(String code)> _promoCodes = {
    'VAPE10': (code) => PromoResult.percentage(10, code),
    'SAVE100': (code) => PromoResult.fixed(100, code),
    'FREESHIP': (code) => PromoResult.freeShipping(code),
    'WELCOME20': (code) => PromoResult.percentage(20, code),
    'CLOUD50': (code) => PromoResult.fixed(50, code),
  };

  /// Validates [rawCode] and returns a [PromoResult].
  static PromoResult validate(String rawCode) {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) return PromoResult.invalid();
    final factory = _promoCodes[code];
    if (factory == null) return PromoResult.invalid();
    return factory(code);
  }

  /// Returns `true` if the code is known.
  static bool isKnown(String rawCode) =>
      _promoCodes.containsKey(rawCode.trim().toUpperCase());

  /// Returns all active codes (useful for admin UI / testing).
  static List<String> get activeCodes => List.unmodifiable(_promoCodes.keys);
}