/// Reusable validation utilities for PH-specific formats
class Validators {
  /// Philippine phone: 09XXXXXXXXX (11 digits) or +639XXXXXXXXX (12 chars)
  static String? validatePHPhone(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Optional
    final clean = value.trim().replaceAll(RegExp(r'[^\d+]'), '');
    if (clean.startsWith('09') && clean.length == 11) return null;
    if (clean.startsWith('+639') && clean.length == 12) return null;
    return 'Enter valid PH phone (09XXXXXXXXX or +639XXXXXXXXX)';
  }

  /// 4-digit Philippine postal code
  static String? validatePHPostalCode(String? value) {
    if (value == null || value.isEmpty) return 'Postal code required';
    final clean = value.trim().replaceAll(RegExp(r'[^\d]'), '');
    if (clean.length == 4) return null;
    return 'Enter 4-digit postal code (e.g. 4600)';
  }

  /// Strong password: 8+ chars, upper/lower/number
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Password required';
    if (value.length < 8) return 'Password must be 8+ characters';
    if (!RegExp(r'(?=.*[a-z])(?=.*[A-Z])(?=.*\d)').hasMatch(value)) {
      return 'Include uppercase, lowercase, and number';
    }
    return null;
  }

  /// Password strength indicator (0-4)
  static int getPasswordStrength(String password) {
    int score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'\d').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*]').hasMatch(password)) score++;
    return score.clamp(0, 4);
  }

  /// Sanitize input before Firestore
  static String? sanitizeInput(String? input) {
    if (input == null || input.isEmpty) return null;
    // Trim + remove HTML/script/dangerous chars
    return input
        .trim()
        .replaceAll(RegExp(r'<script\b[^<]*(?:(?!</script>)<[^<]*)*</script>'), '')
        .replaceAll(RegExp(r'[<>]'), '')
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');
  }

  /// Cart item quantity validation (1-99 or available stock)
  static String? validateCartQuantity(int quantity, {int? maxStock}) {
    if (quantity <= 0) return 'Quantity must be at least 1';
    if (quantity > 99) return 'Max 99 per item';
    if (maxStock != null && quantity > maxStock) {
      return 'Only $maxStock available';
    }
    return null;
  }
}
