import 'package:google_sign_in/google_sign_in.dart';
import '../utils/constants.dart';
 
/// Handles Google OAuth flow.
/// Uses google_sign_in ^6.2.2 API (NOT v7).
/// Returns a [SocialAuthResult] on success, null if the user cancelled.
/// Throws a [SocialAuthException] on failure.
class SocialAuthService {
  SocialAuthService._();
 
  // v6 API: constructor-based instance with serverClientId from constants
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
    serverClientId: kGoogleServerClientId,
  );
 
  // ── Google ────────────────────────────────────────────────────────────────
 
  static Future<SocialAuthResult?> signInWithGoogle() async {
    try {
      // Force account picker every time
      await _googleSignIn.signOut();
 
      // v6 API: .signIn() returns null if cancelled
      final GoogleSignInAccount? account = await _googleSignIn.signIn();
      if (account == null) return null;
 
      return SocialAuthResult(
        email: account.email,
        displayName: account.displayName ?? account.email.split('@').first,
        photoUrl: account.photoUrl,
        provider: SocialProvider.google,
        googleAccount: account,
      );
    } catch (e) {
      throw SocialAuthException('Google sign-in failed: $e');
    }
  }
 
  static Future<void> signOutGoogle() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
  }
}
 
// ── Supporting types ──────────────────────────────────────────────────────────
 
enum SocialProvider { google }
 
class SocialAuthResult {
  const SocialAuthResult({
    required this.email,
    required this.displayName,
    required this.provider,
    this.photoUrl,
    this.googleAccount,
  });
  final String email;
  final String displayName;
  final String? photoUrl;
  final SocialProvider provider;
  final GoogleSignInAccount? googleAccount;
}
 
class SocialAuthException implements Exception {
  const SocialAuthException(this.message);
  final String message;
  @override
  String toString() => message;
}
 