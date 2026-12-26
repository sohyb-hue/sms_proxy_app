import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../constants/api_constants.dart';

/// Global network connectivity & API reachability service.
/// Checks both OS-level interface status and actual reachability to [ApiConstants.baseUrl].
class NetworkService extends GetxService {
  final Connectivity _connectivity = Connectivity();
  final Dio _probeDio = Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 4),
      validateStatus: (_) => true, // Any HTTP status means server is reachable
    ),
  );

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

  /// Marks connection as online (e.g. after a successful API call).
  void markOnline() {
    isOnline.value = true;
  }

  /// Performs a full check: interface availability + real API server reachability.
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

    final reachable = await _canReachServer();
    isOnline.value = reachable;
    return reachable;
  }

  Future<bool> _canReachServer() async {
    try {
      await _probeDio.head('/');
      return true;
    } on DioException catch (e) {
      // If the server returned any HTTP response, we are online.
      return e.response != null;
    } catch (_) {
      return false;
    }
  }

  @override
  void onClose() {
    _subscription?.cancel();
    _lifecycleListener?.dispose();
    _probeDio.close();
    super.onClose();
  }
}
