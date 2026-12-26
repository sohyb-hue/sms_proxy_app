import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/services/device_service.dart';
import '../../../core/services/sms_sender_service.dart';
import '../../auth/data/auth_repository.dart';
import '../data/license_model.dart';
import '../data/license_repository.dart';

class LicenseController extends GetxController {
  final LicenseRepository _licenseRepo;
  final AuthRepository _authRepo;
  final DeviceService _device;
  final SmsSenderService _actions;

  LicenseController(
    this._licenseRepo,
    this._authRepo,
    this._device,
    this._actions,
  );

  final keyController = TextEditingController();
  final nameController = TextEditingController();
  final phoneController = TextEditingController();

  final isLoading = false.obs;
  final isRequesting = false.obs;
  final errorMessage = ''.obs;
  final infoMessage = ''.obs;
  final deviceRequest = Rxn<DeviceRequestModel>();

  StreamSubscription<DeviceRequestModel?>? _requestSub;

  String get deviceId => _device.deviceId;
  String get deviceModel => _device.deviceModel;
  bool get isLoggedIn => _authRepo.currentUser != null;

  @override
  void onInit() {
    super.onInit();
    _watchDeviceRequest();

    final savedKey = _licenseRepo.savedLicenseKey;
    if (savedKey != null && savedKey.isNotEmpty) {
      keyController.text = savedKey;
      activateLicense(silentError: true);
    } else {
      refreshStatus(silent: true);
    }
  }

  void _watchDeviceRequest() {
    _requestSub = _licenseRepo.watchCurrentDeviceRequest().listen((req) async {
      deviceRequest.value = req;
      if (req != null) {
        if (nameController.text.isEmpty && req.customerName.isNotEmpty) {
          nameController.text = req.customerName;
        }
        if (phoneController.text.isEmpty && req.customerPhone.isNotEmpty) {
          phoneController.text = req.customerPhone;
        }
        if (req.isApproved) {
          await _licenseRepo.applyApprovedRequest(req);
          Get.snackbar(
            'تم التفعيل',
            'تمت الموافقة على جهازك من الإدارة، البوابة جاهزة الآن.',
            backgroundColor: Colors.green.shade50,
            colorText: Colors.green.shade900,
          );
          Get.offAllNamed('/gateway');
        }
      }
    });
  }

  Future<void> requestActivation() async {
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    if (name.isEmpty) {
      errorMessage.value = 'يرجى إدخال الاسم أو اسم الجهة.';
      return;
    }

    isRequesting.value = true;
    errorMessage.value = '';
    infoMessage.value = '';
    try {
      final req = await _licenseRepo.submitActivationRequest(
        customerName: name,
        customerPhone: phone,
      );
      deviceRequest.value = req;

      if (req.isApproved) {
        await _licenseRepo.applyApprovedRequest(req);
        Get.offAllNamed('/gateway');
        return;
      }

      if (req.status == 'suspended') {
        errorMessage.value = 'تم إيقاف هذا الجهاز من قبل الإدارة.';
        return;
      }

      infoMessage.value =
          'تم إرسال طلب التفعيل بنجاح. سيتم تفعيل جهازك تلقائياً فور موافقة الإدارة.';

      final msg = 'مرحباً، أطلب تفعيل بوابة الرسائل لهذا الجهاز:\n'
          'الاسم: $name\n'
          'الهاتف: ${phone.isEmpty ? '-' : phone}\n'
          'معرف الجهاز: $deviceId\n'
          'الطراز: $deviceModel';
      try {
        await _actions.openWhatsApp(
          phone: LicenseRepository.adminWhatsAppPhone,
          message: msg,
        );
      } catch (_) {}
    } catch (_) {
      errorMessage.value = 'تعذر إرسال طلب التفعيل، تحقق من اتصال الإنترنت.';
    } finally {
      isRequesting.value = false;
    }
  }

  Future<void> refreshStatus({bool silent = false}) async {
    isLoading.value = true;
    if (!silent) {
      errorMessage.value = '';
      infoMessage.value = '';
    }
    try {
      final req = await _licenseRepo.fetchCurrentDeviceRequest();
      deviceRequest.value = req;
      if (req != null && req.isApproved) {
        await _licenseRepo.applyApprovedRequest(req);
        Get.offAllNamed('/gateway');
        return;
      }
      if (!silent) {
        infoMessage.value = req == null
            ? 'لم يتم العثور على طلب تفعيل لهذا الجهاز بعد.'
            : (req.status == 'pending'
                ? 'طلبك لا يزال قيد المراجعة من الإدارة.'
                : 'حالة الطلب الحالية: ${req.status}');
      }
    } catch (_) {
      if (!silent) {
        errorMessage.value = 'تعذر التحقق من حالة التفعيل.';
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> activateLicense({bool silentError = false}) async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      await _licenseRepo.validateAndBind(keyController.text);
      Get.offAllNamed('/gateway');
    } catch (e) {
      await _licenseRepo.clearValidation();
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (!silentError) {
        errorMessage.value = msg;
        Get.snackbar(
          'فشل التفعيل',
          msg,
          backgroundColor: Colors.red.shade50,
          colorText: Colors.red.shade900,
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> copyDeviceId() async {
    await Clipboard.setData(ClipboardData(text: deviceId));
    infoMessage.value = 'تم نسخ معرف الجهاز: $deviceId';
  }

  Future<void> logout() async {
    await _authRepo.logout();
    Get.offAllNamed('/license');
  }

  @override
  void onClose() {
    _requestSub?.cancel();
    keyController.dispose();
    nameController.dispose();
    phoneController.dispose();
    super.onClose();
  }
}
