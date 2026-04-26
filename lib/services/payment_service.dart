import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
 
/// Result from a successful payment link creation.
class PaymentLinkResult {
  const PaymentLinkResult({
    required this.checkoutUrl,
    required this.linkId,
  });
  final String checkoutUrl;
  final String linkId;
}
 
/// Calls PayMongo REST API directly from Flutter using the PUBLIC key.
///
/// Architecture (Option 2 — no Cloud Functions required):
///   Flutter → PayMongo /v1/links (public key) → checkout URL
///   Customer pays on PayMongo page → redirected back to app
///   Admin manually confirms payment OR you upgrade to Blaze later
///   to add the webhook that auto-updates paymentStatus in Firestore.
///
/// IMPORTANT: Only the PUBLIC key is used here. Never put the secret key
/// in Flutter code. The public key is safe to embed in the client.
class PaymentService {
  // ---------------------------------------------------------------------------
  // Keys — swap to live keys when going to production
  // ---------------------------------------------------------------------------
  static const _testPublicKey = 'pk_test_caBhDAmGu1NvU5GJtFtLYM9y';
  static const _livePublicKey = 'pk_live_GnUg26JeeKYQxDDhFSAKVvmE';
 
  // Set to true when ready for production.
  static const bool _isLive = true;
 
  static String get _publicKey => _isLive ? _livePublicKey : _testPublicKey;
 
  static String get _authHeader {
    final encoded = base64Encode(utf8.encode('$_publicKey:'));
    return 'Basic $encoded';
  }
 
  static const _baseUrl = 'https://api.paymongo.com/v1';
 
  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------
 
  /// Creates a PayMongo payment link and opens it in the external browser.
  /// Called directly from checkout_screen after the order is saved.
  static Future<void> payWithPayMongo({
    required String orderId,
    required double amount,
    required String description,
    required BuildContext context,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
 
    messenger.showSnackBar(
      const SnackBar(content: Text('Preparing secure payment\u2026')),
    );
 
    final result = await createPaymentLink(
      orderId: orderId,
      amount: amount,
      description: description,
    );
 
    if (result == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not create payment link. Please try again or use Cash on Delivery.',
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }
 
    await launchCheckout(result.checkoutUrl);
  }
 
  /// POSTs to PayMongo /v1/links and returns the checkout URL + link ID.
  /// Returns null on any failure so callers can fall back gracefully.
  static Future<PaymentLinkResult?> createPaymentLink({
    required String orderId,
    required double amount,
    required String description,
  }) async {
    // PayMongo requires integer centavos (e.g. P428.00 -> 42800).
    final amountCentavos = (amount * 100).round();
 
    // Minimum transaction is P100 (10000 centavos).
    if (amountCentavos < 10000) {
      debugPrint('PaymentService: amount too low for PayMongo (min P100)');
      return null;
    }
 
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/links'),
        headers: {
          'Authorization': _authHeader,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'data': {
            'attributes': {
              'amount': amountCentavos,
              'description': description,
              'remarks': orderId, // stored so admin can match payment to order
            },
          },
        }),
      ).timeout(const Duration(seconds: 20));
 
      if (response.statusCode == 200 || response.statusCode == 201) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final attrs = json['data']['attributes'] as Map<String, dynamic>;
        final linkId = json['data']['id'] as String;
        final checkoutUrl = attrs['checkout_url'] as String;
        return PaymentLinkResult(checkoutUrl: checkoutUrl, linkId: linkId);
      } else {
        final error = jsonDecode(response.body);
        final detail = error['errors']?[0]?['detail'] ?? 'Unknown error';
        debugPrint('PayMongo error ${response.statusCode}: $detail');
        return null;
      }
    } catch (e) {
      debugPrint('PaymentService.createPaymentLink exception: $e');
      return null;
    }
  }
 
  /// Opens the PayMongo hosted checkout page in the phone's browser.
  static Future<void> launchCheckout(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint('PaymentService: could not launch $url');
    }
  }
}
 