import 'package:flutter/material.dart';

/// Google sign-in button for login/register screens.
/// Pass [isLoading] to disable button and show a spinner while auth is in progress.
class SocialSignInButtons extends StatelessWidget {
const SocialSignInButtons({
    super.key,
    required this.onGooglePressed,
    this.isLoading = false,
  });

  final VoidCallback onGooglePressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),

        // ── Google ──────────────────────────────────────────────────────
        OutlinedButton.icon(
          onPressed: isLoading ? null : onGooglePressed,
          icon: isLoading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Icon(
                  Icons.g_mobiledata_rounded,
                  size: 24,
                  color: Colors.white,
                ),
          label: const Text('Continue with Google'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white70),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
