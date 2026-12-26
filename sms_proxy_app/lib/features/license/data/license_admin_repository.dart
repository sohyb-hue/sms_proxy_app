import 'dart:math';
import 'package:firebase_database/firebase_database.dart';
import '../../../core/constants/firebase_paths.dart';
import 'license_model.dart';

class LicenseAdminRepository {
  final FirebaseDatabase _db = FirebaseDatabase.instance;

  Stream<List<DeviceRequestModel>> watchDeviceRequests() {
    return _db.ref(FirebasePaths.deviceRequests).onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) return <DeviceRequestModel>[];

      final items = raw.entries
          .where((e) => e.value is Map)
          .map(
            (e) => DeviceRequestModel.fromMap(
              e.key.toString(),
              e.value as Map,
            ),
          )
          .toList();
      items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return items;
    });
  }

  Future<List<DeviceRequestModel>> listDeviceRequests() async {
    final event = await _db.ref(FirebasePaths.deviceRequests).once();
    final raw = event.snapshot.value;
    if (raw is! Map) return [];

    final items = raw.entries
        .where((e) => e.value is Map)
        .map(
          (e) => DeviceRequestModel.fromMap(
            e.key.toString(),
            e.value as Map,
          ),
        )
        .toList();
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  Future<List<LicenseModel>> listLicenses() async {
    final event = await _db.ref(FirebasePaths.licenses).once();
    final raw = event.snapshot.value;
    if (raw is! Map) return [];

    final items = raw.entries
        .where((e) => e.value is Map)
        .map((e) => LicenseModel.fromMap(e.key.toString(), e.value as Map))
        .toList();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Future<void> approveDeviceRequest({
    required DeviceRequestModel request,
    required String proxyId,
    int durationDays = 365,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final expiresAt = now + durationDays * Duration.millisecondsPerDay;
    final generatedKey = request.licenseKey.isNotEmpty
        ? request.licenseKey
        : _generateKey();

    await _db.ref(FirebasePaths.deviceRequest(request.deviceId)).update({
      'status': 'approved',
      'proxyId': proxyId.trim(),
      'licenseKey': generatedKey,
      'expiresAt': expiresAt,
      'updatedAt': now,
    });

    await _db.ref(FirebasePaths.license(generatedKey)).set({
      'status': 'active',
      'type': 'proxy',
      'isAdmin': false,
      'proxyId': proxyId.trim(),
      'customerName': request.customerName,
      'allowedPhone': request.customerPhone,
      'assignedUid': '',
      'boundDeviceId': request.deviceId,
      'maxDevices': 1,
      'expiresAt': expiresAt,
      'createdAt': now,
    });
  }

  Future<void> updateDeviceStatus(DeviceRequestModel req, String status) async {
    await _db.ref(FirebasePaths.deviceRequest(req.deviceId)).update({
      'status': status,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
    if (req.licenseKey.isNotEmpty) {
      await _db.ref(FirebasePaths.license(req.licenseKey)).update({
        'status': status == 'approved' ? 'active' : status,
      });
    }
  }

  Future<void> createLicense({
    required String licenseKey,
    required String proxyId,
    required String customerName,
    required String allowedPhone,
    int durationDays = 365,
  }) {
    final key = licenseKey.trim().isEmpty
        ? _generateKey()
        : licenseKey.trim().toUpperCase();
    final now = DateTime.now().millisecondsSinceEpoch;
    final expiresAt = now + durationDays * Duration.millisecondsPerDay;

    return _db.ref(FirebasePaths.license(key)).set({
      'status': 'active',
      'type': 'proxy',
      'isAdmin': false,
      'proxyId': proxyId.trim(),
      'customerName': customerName.trim(),
      'allowedPhone': allowedPhone.trim(),
      'assignedUid': '',
      'boundDeviceId': '',
      'maxDevices': 1,
      'expiresAt': expiresAt,
      'createdAt': now,
    });
  }

  Future<void> updateLicenseStatus(String key, String status) {
    return _db.ref(FirebasePaths.license(key)).update({'status': status});
  }

  Future<void> clearLicenseDevice(String key) {
    return _db.ref(FirebasePaths.license(key)).update({'boundDeviceId': ''});
  }

  Future<void> extendLicense(LicenseModel item, int addDays) {
    final base = max(item.expiresAt, DateTime.now().millisecondsSinceEpoch);
    final nextExpiry = base + addDays * Duration.millisecondsPerDay;
    return _db.ref(FirebasePaths.license(item.key)).update({
      'status': 'active',
      'expiresAt': nextExpiry,
    });
  }

  String _generateKey() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    String part(int len) =>
        List.generate(len, (_) => chars[rnd.nextInt(chars.length)]).join();
    return 'LIC-${part(4)}-${part(4)}';
  }
}
