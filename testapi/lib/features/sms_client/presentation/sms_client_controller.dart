import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../data/sms_client_model.dart';
import '../data/sms_client_repository.dart';

class SmsClientController extends GetxController {
  final SmsClientRepository _repo;

  SmsClientController(this._repo);

  final proxyPhoneController = TextEditingController();
  final phoneController = TextEditingController(text: '+967');
  final bodyController = TextEditingController();

  final activeConfig = Rxn<ProxyConfig>();
  final isConnecting = false.obs;
  final isSending = false.obs;
  final messages = <SmsClientMessage>[].obs;

  StreamSubscription<List<SmsClientMessage>>? _messagesSub;

  @override
  void onInit() {
    super.onInit();
    final saved = _repo.savedConfig;
    if (saved != null) {
      activeConfig.value = saved;
      proxyPhoneController.text = saved.proxyPhone;
      _subscribeMessages(saved.proxyId);
    }
  }

  Future<void> connectByPhone() async {
    final phone = proxyPhoneController.text.trim();
    if (phone.isEmpty) {
      Get.snackbar('تنبيه', 'يرجى إدخال رقم هاتف البوابة');
      return;
    }

    isConnecting.value = true;
    try {
      final config = await _repo.connectByPhone(phone);
      activeConfig.value = config;
      _subscribeMessages(config.proxyId);
      Get.snackbar(
        'تم الربط بنجاح',
        'تم ربط التطبيق بالبوابة (${config.proxyId})',
        backgroundColor: Colors.green.shade50,
        colorText: Colors.green.shade900,
      );
    } catch (e) {
      Get.snackbar(
        'تعذر الربط',
        e.toString().replaceFirst('Exception: ', ''),
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    } finally {
      isConnecting.value = false;
    }
  }

  Future<void> disconnectProxy() async {
    await _messagesSub?.cancel();
    _messagesSub = null;
    await _repo.clearConfig();
    activeConfig.value = null;
    messages.clear();
  }

  void _subscribeMessages(String proxyId) {
    _messagesSub?.cancel();
    _messagesSub = _repo.watchMyMessages(proxyId).listen((list) {
      messages.assignAll(list);
    });
  }

  Future<void> sendSms() async {
    final config = activeConfig.value;
    if (config == null) return;

    final to = phoneController.text.trim();
    final body = bodyController.text.trim();

    if (to.isEmpty || body.isEmpty) {
      Get.snackbar('تنبيه', 'يرجى إدخال رقم المستلم ونص الرسالة');
      return;
    }

    isSending.value = true;
    try {
      await _repo.sendSmsRequest(
        proxyId: config.proxyId,
        to: to,
        body: body,
      );
      bodyController.clear();
      Get.snackbar(
        'تم الإرسال',
        'تمت إضافة الرسالة للإرسال عبر البوابة',
        backgroundColor: Colors.green.shade50,
        colorText: Colors.green.shade900,
      );
    } catch (e) {
      Get.snackbar(
        'فشل الإرسال',
        e.toString().replaceFirst('Exception: ', ''),
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    } finally {
      isSending.value = false;
    }
  }

  @override
  void onClose() {
    _messagesSub?.cancel();
    proxyPhoneController.dispose();
    phoneController.dispose();
    bodyController.dispose();
    super.onClose();
  }
}
