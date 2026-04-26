import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  List<ConnectivityResult>? _currentStatus;
  final ValueNotifier<bool> isOnlineNotifier = ValueNotifier<bool>(true);

  /// Initialize connectivity monitoring
  Future<void> init() async {
    _currentStatus = await _connectivity.checkConnectivity();
    _updateNotifier();
    
    _connectivity.onConnectivityChanged.listen((List<ConnectivityResult> results) {
      _currentStatus = results;
      _updateNotifier();
    });
  }

  /// Check if currently online (wifi/mobile)
  bool get isOnline => _isOnline(_currentStatus);

  /// Future check - wait for connectivity result
  Future<bool> checkConnectivity() async {
    _currentStatus = await _connectivity.checkConnectivity();
    return _isOnline(_currentStatus);
  }

  /// Show error dialog if offline
  Future<bool> requireOnline({
    required BuildContext context,
    String? errorTitle,
    String? errorMessage,
  }) async {
    if (isOnline) return true;

    final result = await checkConnectivity();
    if (result) return true;

    if (context.mounted) {
      _showOfflineDialog(
        context,
        errorTitle ?? 'No Internet Connection',
        errorMessage ?? 'You need an internet connection to place an order.',
      );
    }
    
    return false;
  }

  void _updateNotifier() {
    isOnlineNotifier.value = _isOnline(_currentStatus);
  }

  bool _isOnline(List<ConnectivityResult>? results) {
    if (results == null || results.isEmpty) return false;
    return results.any((result) => 
           result == ConnectivityResult.mobile || 
           result == ConnectivityResult.wifi ||
           result == ConnectivityResult.ethernet);
  }

  void _showOfflineDialog(BuildContext context, String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  /// Dispose (call from main app dispose)
  void dispose() {
    isOnlineNotifier.dispose();
  }
}



