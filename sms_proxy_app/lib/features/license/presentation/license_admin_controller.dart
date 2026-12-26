import 'dart:async';
import 'package:get/get.dart';
import '../../auth/data/auth_repository.dart';
import '../data/license_admin_repository.dart';
import '../data/license_model.dart';
import '../data/license_repository.dart';

class LicenseAdminController extends GetxController {
  final LicenseAdminRepository _repo;
  final AuthRepository _authRepo;
  final LicenseRepository _licenseRepo;

  LicenseAdminController(this._repo, this._authRepo, this._licenseRepo);

  final isLoading = true.obs;
  final isBusy = false.obs;
  final selectedTab = 0.obs;
  final deviceRequests = <DeviceRequestModel>[].obs;
  final licenseKeys = <LicenseModel>[].obs;
  final feedbackMessage = RxnString();
  final isErrorFeedback = false.obs;

  StreamSubscription<List<DeviceRequestModel>>? _requestsSub;

  bool get isAdmin => _authRepo.isAdmin || _licenseRepo.isAdmin;
  int get pendingCount =>
      deviceRequests.where((r) => r.status == 'pending').length;

  @override
  void onInit() {
    super.onInit();
    if (isAdmin) {
      _subscribeDeviceRequests();
      loadAll();
    } else {
      isLoading.value = false;
      isErrorFeedback.value = true;
      feedbackMessage.value = 'غير مصرح بالدخول إلى لوحة الإدارة.';
    }
  }

  void _subscribeDeviceRequests() {
    _requestsSub?.cancel();
    _requestsSub = _repo.watchDeviceRequests().listen(
      (list) {
        deviceRequests.assignAll(list);
        isLoading.value = false;
      },
      onError: (_) {
        isErrorFeedback.value = true;
        feedbackMessage.value = 'تعذر استقبال طلبات الأجهزة، تحقق من الصلاحيات.';
        isLoading.value = false;
      },
    );
  }

  @override
  void onClose() {
    _requestsSub?.cancel();
    super.onClose();
  }

  Future<void> loadAll() async {
    if (!isAdmin) return;
    isLoading.value = true;
    try {
      final results = await Future.wait([
        _repo.listDeviceRequests(),
        _repo.listLicenses(),
      ]);
      deviceRequests.assignAll(results[0] as List<DeviceRequestModel>);
      licenseKeys.assignAll(results[1] as List<LicenseModel>);
    } catch (_) {
      isErrorFeedback.value = true;
      feedbackMessage.value = 'تعذر تحميل البيانات، تحقق من اتصال الإنترنت.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> approveDevice(
    DeviceRequestModel req, {
    required String proxyId,
    int durationDays = 365,
  }) async {
    await _runAction(
      () => _repo.approveDeviceRequest(
        request: req,
        proxyId: proxyId,
        durationDays: durationDays,
      ),
      'تمت الموافقة وتجهيز البوابة للجهاز بنجاح.',
    );
  }

  Future<void> updateDeviceStatus(DeviceRequestModel req, String status) async {
    await _runAction(
      () => _repo.updateDeviceStatus(req, status),
      'تم تحديث حالة الجهاز بنجاح.',
    );
  }

  Future<void> createLicense({
    required String licenseKey,
    required String proxyId,
    required String customerName,
    required String allowedPhone,
    int durationDays = 365,
  }) async {
    await _runAction(
      () => _repo.createLicense(
        licenseKey: licenseKey,
        proxyId: proxyId,
        customerName: customerName,
        allowedPhone: allowedPhone,
        durationDays: durationDays,
      ),
      'تم إنشاء رمز التفعيل بنجاح.',
    );
  }

  Future<void> updateLicenseStatus(LicenseModel item, String status) async {
    await _runAction(
      () => _repo.updateLicenseStatus(item.key, status),
      'تم تحديث حالة الترخيص.',
    );
  }

  Future<void> clearLicenseDevice(LicenseModel item) async {
    await _runAction(
      () => _repo.clearLicenseDevice(item.key),
      'تم فك ارتباط الرمز بالجهاز.',
    );
  }

  Future<void> extendLicense(LicenseModel item, int days) async {
    await _runAction(
      () => _repo.extendLicense(item, days),
      'تم تمديد صلاحية الترخيص.',
    );
  }

  Future<void> _runAction(
    Future<void> Function() action,
    String successText,
  ) async {
    isBusy.value = true;
    feedbackMessage.value = null;
    try {
      await action();
      await loadAll();
      isErrorFeedback.value = false;
      feedbackMessage.value = successText;
    } catch (_) {
      isErrorFeedback.value = true;
      feedbackMessage.value = 'تعذر تنفيذ العملية، تأكد من الصلاحيات والإنترنت.';
    } finally {
      isBusy.value = false;
    }
  }
}
