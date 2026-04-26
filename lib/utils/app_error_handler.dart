import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide FirebaseException;

class AppErrorHandler {
  /// Formats Firebase error codes to user-friendly messages
  static String formatError(Object error, {StackTrace? stackTrace}) {
    final message = error.toString();
    if (error is FirebaseException || error is FirebaseAuthException) {
      return switch ((error as dynamic).code) {
        'invalid-argument' => 'Invalid input provided',
        'permission-denied' => 'Permission denied. Please check your account.',
        'not-found' => 'Item not found',
        'already-exists' => 'Item already exists',
        'resource-exhausted' => 'Too many requests. Please try again later.',
        'cancelled' => 'Operation cancelled',
        'deadline-exceeded' => 'Request timed out',
        'unauthenticated' => 'Please sign in again',
        _ => 'Server error: ${(error as dynamic).message}',
      };
    }
    if (message.contains('network') || message.contains('timeout')) {
      return 'Network error. Please check your connection.';
    }
    if (message.contains('stock')) {
      return message; // Preserve stock-specific messages
    }
    return 'Something went wrong. Please try again.';
  }

  /// Shows error SnackBar with consistent styling
  static void showErrorSnackBar(
    BuildContext context,
    Object error, {
    Duration duration = const Duration(seconds: 4),
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(formatError(error))),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        duration: duration,
        behavior: SnackBarBehavior.floating,
      ));
  }

  /// Shows success SnackBar
  static void showSuccessSnackBar(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green.shade600,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ));
  }
}
