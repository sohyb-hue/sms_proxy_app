import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Global network connectivity & internet reachability service.
class NetworkService extends GetxService {
  final Connectivity _connectivity = Connectivity();

  final isOnline = true.obs;
  final isChecking = false.obs;
  final connectionType = ConnectivityResult.none.obs;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  AppLifecycleListener? _lifecycleListener;

  String get connectionLabel {
    if (!isOnline.value) return 'غير متصل';
    switch (connectionType.value) {
      case ConnectivityResult.wifi:
        return 'Wi-Fi';
      case ConnectivityResult.mobile:
        return 'بيانات الجوال';
      case ConnectivityResult.ethernet:
        return 'Ethernet';
      case ConnectivityResult.vpn:
        return 'VPN';
      case ConnectivityResult.none:
        return 'غير متصل';
      default:
        return 'متصل';
    }
  }

  Future<NetworkService> init() async {
    await checkConnection();

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _handleConnectivityResults(results);
    });

    _lifecycleListener = AppLifecycleListener(
      onResume: () => checkConnection(),
    );

    return this;
  }

  void markOnline() {
    isOnline.value = true;
  }

  Future<bool> checkConnection() async {
    isChecking.value = true;
    try {
      final results = await _connectivity.checkConnectivity();
      return await _handleConnectivityResults(results);
    } finally {
      isChecking.value = false;
    }
  }

  Future<bool> _handleConnectivityResults(
    List<ConnectivityResult> results,
  ) async {
    final active = results.firstWhere(
      (r) => r != ConnectivityResult.none,
      orElse: () => ConnectivityResult.none,
    );
    connectionType.value = active;

    if (active == ConnectivityResult.none) {
      isOnline.value = false;
      return false;
    }

    final reachable = await _hasInternet();
    isOnline.value = reachable;
    return reachable;
  }

  Future<bool> _hasInternet() async {
    try {
      final result = await InternetAddress.lookup('firebase.google.com')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  void onClose() {
    _subscription?.cancel();
    _lifecycleListener?.dispose();
    super.onClose();
  }
}
