import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

enum NetworkStatus { online, offline }

class ConnectivityService with ChangeNotifier {
  ConnectivityService() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final wasOnline = _status == NetworkStatus.online;
      final result = results.firstOrNull ?? ConnectivityResult.none;
      _status = _hasInternet(result) ? NetworkStatus.online : NetworkStatus.offline;
      if (wasOnline != (_status == NetworkStatus.online)) {
        notifyListeners();
        debugPrint('🔗 Network: ${_status.name.toUpperCase()}');
      }
    });
    // Initial check
    unawaited(_checkInitialStatus());
  }

  NetworkStatus _status = NetworkStatus.offline;
  late final StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;

  NetworkStatus get status => _status;
  bool get isOnline => _status == NetworkStatus.online;

  Future<void> _checkInitialStatus() async {
    final results = await Connectivity().checkConnectivity();
    final result = results.isNotEmpty ? results.first : ConnectivityResult.none;
    _status = _hasInternet(result) ? NetworkStatus.online : NetworkStatus.offline;
    notifyListeners();
  }

  bool _hasInternet(ConnectivityResult result) {
    switch (result) {
      case ConnectivityResult.wifi:
      case ConnectivityResult.mobile:
      case ConnectivityResult.ethernet:
      case ConnectivityResult.bluetooth:
        return true;
      case ConnectivityResult.none:
      case ConnectivityResult.vpn:
      case ConnectivityResult.other:
      case ConnectivityResult.satellite:
        return false;
    }
  }

  @override
  void dispose() {
    _connectivitySubscription.cancel();
    super.dispose();
  }
}
