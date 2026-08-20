import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityController extends ChangeNotifier {
  ConnectivityController({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity() {
    _init();
  }

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline = true;
  bool _wasOnline = true;

  bool get isOnline => _isOnline;

  bool get justCameOnline => _isOnline && !_wasOnline;

  bool get justWentOffline => !_isOnline && _wasOnline;

  Future<void> _init() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _apply(results, notify: false);
      _wasOnline = _isOnline;
    } catch (_) {
      _isOnline = false;
      _wasOnline = false;
    }

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _wasOnline = _isOnline;
      _apply(results, notify: true);
    });
  }

  void _apply(List<ConnectivityResult> results, {required bool notify}) {
    final online = results.any(
      (r) =>
          r == ConnectivityResult.mobile ||
          r == ConnectivityResult.wifi ||
          r == ConnectivityResult.ethernet ||
          r == ConnectivityResult.vpn ||
          r == ConnectivityResult.other,
    );
    if (_isOnline != online) {
      _isOnline = online;
      if (notify) notifyListeners();
    } else if (notify && _isOnline && !_wasOnline) {
      notifyListeners();
    }
  }

  void acknowledgeOnlineTransition() {
    _wasOnline = _isOnline;
  }

  void acknowledgeOfflineTransition() {
    _wasOnline = _isOnline;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
