import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:get_storage/get_storage.dart';

import '../../../core/constants/firebase_paths.dart';
import '../../../core/services/device_service.dart';
import 'license_model.dart';

class LicenseRepository {
  static const String adminWhatsAppPhone = '+967770000001';

  final FirebaseDatabase _db = FirebaseDatabase.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GetStorage _box = GetStorage();
  final DeviceService _device;

  LicenseRepository(this._device);

  String? get savedLicenseKey => _box.read<String>('licenseKey');
  String? get savedProxyId => _box.read<String>('proxyId');
  bool get isLocallyMarkedValid {
    final valid = _box.read<bool>('licenseValid') ?? false;
    final boundDevice = _box.read<String>('boundDeviceId') ?? '';
    final proxy = _box.read<String>('proxyId') ?? '';
    final expiresAt = _box.read<int>('expiresAt') ?? 0;
    final notExpired =
        expiresAt == 0 || DateTime.now().millisecondsSinceEpoch < expiresAt;
    return valid &&
        boundDevice == _device.deviceId &&
        proxy.isNotEmpty &&
        notExpired;
  }

  bool get isAdmin => _box.read<bool>('isAdmin') ?? false;

  Future<DeviceRequestModel?> fetchCurrentDeviceRequest() async {
    final event = await _db
        .ref(FirebasePaths.deviceRequest(_device.deviceId))
        .once();
    final snap = event.snapshot;
    if (!snap.exists || snap.value is! Map) return null;
    return DeviceRequestModel.fromMap(_device.deviceId, snap.value as Map);
  }

  /// Real-time stream so a waiting phone auto-activates the moment Admin approves it.
  Stream<DeviceRequestModel?> watchCurrentDeviceRequest() {
    return _db.ref(FirebasePaths.deviceRequest(_device.deviceId)).onValue.map((
      event,
    ) {
      final snap = event.snapshot;
      if (!snap.exists || snap.value is! Map) return null;
      return DeviceRequestModel.fromMap(_device.deviceId, snap.value as Map);
    });
  }

  Future<DeviceRequestModel> submitActivationRequest({
    required String customerName,
    required String customerPhone,
  }) async {
    final existing = await fetchCurrentDeviceRequest();
    if (existing != null && existing.isApproved) {
      await applyApprovedRequest(existing);
      return existing;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final payload = {
      'deviceId': _device.deviceId,
      'deviceModel': _device.deviceModel,
      'customerName': customerName.trim(),
      'customerPhone': customerPhone.trim(),
      'status': existing?.status == 'suspended' ? 'suspended' : 'pending',
      'proxyId': existing?.proxyId ?? '',
      'licenseKey': existing?.licenseKey ?? '',
      'expiresAt': existing?.expiresAt ?? 0,
      'createdAt': existing?.createdAt ?? now,
      'updatedAt': now,
    };

    await _db.ref(FirebasePaths.deviceRequest(_device.deviceId)).set(payload);
    return DeviceRequestModel.fromMap(_device.deviceId, payload);
  }

  Future<void> applyApprovedRequest(DeviceRequestModel req) async {
    await _box.write('proxyId', req.proxyId);
    if (req.licenseKey.isNotEmpty) {
      await _box.write('licenseKey', req.licenseKey);
    }
    await _box.write('boundDeviceId', _device.deviceId);
    await _box.write('expiresAt', req.expiresAt);
    await _box.write('licenseValid', true);
  }

  Future<LicenseModel> validateAndBind(String rawKey) async {
    final key = rawKey.trim().toUpperCase();
    if (key.isEmpty) {
      throw Exception('يرجى إدخال رمز التفعيل.');
    }

    final event = await _db.ref(FirebasePaths.license(key)).once();
    final snap = event.snapshot;
    if (!snap.exists || snap.value is! Map) {
      throw Exception('رمز التفعيل غير موجود.');
    }

    final license = LicenseModel.fromMap(key, snap.value as Map);

    if (license.status != 'active') {
      throw Exception('هذا الترخيص غير نشط حالياً.');
    }
    if (license.isExpired) {
      throw Exception('انتهت صلاحية هذا الترخيص.');
    }
    if (!license.supportsProxy) {
      throw Exception('هذا الرمز غير مخصص لتطبيق البوابة.');
    }

    final uid = _auth.currentUser?.uid;
    if (license.assignedUid != null &&
        license.assignedUid!.isNotEmpty &&
        uid != null &&
        license.assignedUid != uid) {
      throw Exception('هذا الرمز مرتبط بحساب آخر.');
    }

    final currentDevice = _device.deviceId;
    if (license.boundDeviceId != null &&
        license.boundDeviceId!.isNotEmpty &&
        license.boundDeviceId != currentDevice) {
      throw Exception('هذا الرمز مفعّل بالفعل على جهاز آخر.');
    }

    if (license.boundDeviceId == null || license.boundDeviceId!.isEmpty) {
      try {
        await _db
            .ref('${FirebasePaths.license(key)}/boundDeviceId')
            .set(currentDevice);
      } catch (_) {}
    }

    await _box.write('licenseKey', key);
    await _box.write('proxyId', license.proxyId);
    await _box.write('boundDeviceId', _device.deviceId);
    await _box.write('expiresAt', license.expiresAt);
    final isMasterAdmin = license.isAdmin || key == 'LIC-PROXY-0001';
    await _box.write('isAdmin', isMasterAdmin);
    await _box.write('licenseValid', true);
    return license;
  }

  /// Real-time listener on /licenses/{key}/status for instant revocation.
  /// Only emits non-active status when the node actually exists and is explicitly revoked/suspended.
  Stream<String> watchLicenseStatus(String key) {
    return _db
        .ref('${FirebasePaths.license(key)}/status')
        .onValue
        .where((event) => event.snapshot.exists && event.snapshot.value != null)
        .map((event) => event.snapshot.value.toString());
  }

  Future<void> clearValidation() => _box.write('licenseValid', false);
}
