import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/network/network_service.dart';
import '../../../core/services/sms_sender_service.dart';
import '../../auth/data/auth_repository.dart';
import '../../license/data/license_repository.dart';
import '../data/gateway_repository.dart';
import '../data/sms_message_model.dart';

class GatewayController extends GetxController {
  final GatewayRepository _gatewayRepo;
  final AuthRepository _authRepo;
  final LicenseRepository _licenseRepo;
  final SmsSenderService _smsSender;
  final NetworkService _network;

  GatewayController(
    this._gatewayRepo,
    this._authRepo,
    this._licenseRepo,
    this._smsSender,
    this._network,
  );

  final isRunning = false.obs;
  final hasPermissions = false.obs;
  final sentCount = 0.obs;
  final failedCount = 0.obs;
  final logs = <SmsMessageModel>[].obs;

  final List<SmsMessageModel> _pendingQueue = [];
  bool _isDraining = false;

  StreamSubscription<SmsMessageModel>? _queueSub;
  StreamSubscription<String>? _licenseSub;
  Timer? _heartbeatTimer;

  String get proxyId =>
      _licenseRepo.savedProxyId ?? _authRepo.savedProxyId ?? 'proxy_01';
  String get licenseKey => _licenseRepo.savedLicenseKey ?? '';
  String get userEmail => _authRepo.currentUser?.email ?? 'جهاز مفعّل';
  bool get isAdmin => _authRepo.isAdmin || _licenseRepo.isAdmin;
  bool get isOnline => _network.isOnline.value;

  @override
  void onInit() {
    super.onInit();
    _checkPermissions();
    _watchLicenseRevocation();
  }

  Future<void> _checkPermissions() async {
    final sms = await Permission.sms.status;
    final phone = await Permission.phone.status;
    hasPermissions.value = sms.isGranted && phone.isGranted;
  }

  Future<bool> requestPermissions() async {
    final statuses = await [
      Permission.sms,
      Permission.phone,
      Permission.notification,
    ].request();

    final granted =
        (statuses[Permission.sms]?.isGranted ?? false) &&
        (statuses[Permission.phone]?.isGranted ?? false);
    hasPermissions.value = granted;

    if (!granted) {
      Get.snackbar(
        'صلاحيات مطلوبة',
        'يرجى السماح بصلاحية إرسال الرسائل (SMS) وحالة الهاتف لتشغيل البوابة.',
        backgroundColor: Colors.orange.shade50,
        colorText: Colors.orange.shade900,
      );
    }
    return granted;
  }

  void _watchLicenseRevocation() {
    if (licenseKey.isEmpty) return;
    _licenseSub = _licenseRepo.watchLicenseStatus(licenseKey).listen((status) async {
      if (status != 'active') {
        await stopGateway();
        await _licenseRepo.clearValidation();
        Get.snackbar(
          'تم إيقاف الترخيص',
          'لم يعد هذا الترخيص نشطاً ($status).',
          backgroundColor: Colors.red.shade50,
          colorText: Colors.red.shade900,
        );
        Get.offAllNamed('/license');
      }
    });
  }

  Future<void> toggleGateway() async {
    if (isRunning.value) {
      await stopGateway();
    } else {
      await startGateway();
    }
  }

  Future<void> startGateway() async {
    if (isRunning.value) return;
    if (!await requestPermissions()) return;

    final uid = _authRepo.currentUser?.uid;

    isRunning.value = true;
    if (uid != null) {
      await _gatewayRepo.setOnlineStatus(uid, true);
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _gatewayRepo.sendHeartbeat(uid);
      });
    }

    _queueSub?.cancel();
    _queueSub = _gatewayRepo.watchQueuedMessages(proxyId).listen((msg) {
      _pendingQueue.add(msg);
      _drainQueue();
    });

    Get.snackbar(
      'البوابة تعمل',
      'بدأ الاستماع لطلبات الرسائل على $proxyId',
      backgroundColor: Colors.green.shade50,
      colorText: Colors.green.shade900,
    );
  }

  Future<void> stopGateway() async {
    isRunning.value = false;
    _queueSub?.cancel();
    _queueSub = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;

    final uid = _authRepo.currentUser?.uid;
    if (uid != null) {
      try {
        await _gatewayRepo.setOnlineStatus(uid, false);
      } catch (_) {}
    }
  }

  Future<void> _drainQueue() async {
    if (_isDraining) return;
    _isDraining = true;

    try {
      while (isRunning.value && _pendingQueue.isNotEmpty) {
        final msg = _pendingQueue.removeAt(0);

        final claimed = await _gatewayRepo.claimMessage(proxyId, msg.id);
        if (!claimed) continue;

        _upsertLog(msg.copyWith(status: 'processing'));

        try {
          await _smsSender.sendSms(to: msg.to, body: msg.body);
          await _gatewayRepo.markSent(proxyId, msg.id);
          sentCount.value++;
          _upsertLog(msg.copyWith(status: 'sent'));
        } catch (e) {
          final err = e.toString().replaceFirst('Exception: ', '');
          await _gatewayRepo.markFailed(proxyId, msg.id, err);
          failedCount.value++;
          _upsertLog(msg.copyWith(status: 'failed', error: err));
        }

        // Small delay between SMS messages to avoid carrier throttling
        await Future.delayed(const Duration(milliseconds: 1500));
      }
    } finally {
      _isDraining = false;
    }
  }

  void _upsertLog(SmsMessageModel item) {
    final idx = logs.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      logs[idx] = item;
    } else {
      logs.insert(0, item);
      if (logs.length > 100) logs.removeLast();
    }
  }

  Future<void> logout() async {
    await stopGateway();
    await _authRepo.logout();
    Get.offAllNamed('/license');
  }

  @override
  void onClose() {
    stopGateway();
    _licenseSub?.cancel();
    super.onClose();
  }
}
