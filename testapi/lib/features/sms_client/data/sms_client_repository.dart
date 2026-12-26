import 'package:firebase_database/firebase_database.dart';
import 'package:get_storage/get_storage.dart';
import 'sms_client_model.dart';

class ProxyConfig {
  final String proxyId;
  final String proxyPhone;
  final String customerName;

  const ProxyConfig({
    required this.proxyId,
    required this.proxyPhone,
    required this.customerName,
  });
}

class SmsClientRepository {
  final FirebaseDatabase _db = FirebaseDatabase.instance;
  final GetStorage _box = GetStorage();

  String get clientId {
    var id = _box.read<String>('sms_client_id');
    if (id == null || id.isEmpty) {
      id = 'client_${DateTime.now().millisecondsSinceEpoch}';
      _box.write('sms_client_id', id);
    }
    return id;
  }

  ProxyConfig? get savedConfig {
    final proxyId = _box.read<String>('sms_proxy_id') ?? '';
    final proxyPhone = _box.read<String>('sms_proxy_phone') ?? '';
    final customerName = _box.read<String>('sms_proxy_name') ?? '';
    if (proxyId.isEmpty) return null;
    return ProxyConfig(
      proxyId: proxyId,
      proxyPhone: proxyPhone,
      customerName: customerName,
    );
  }

  String _normalizePhone(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('967') && digits.length > 9) {
      return digits.substring(3);
    }
    if (digits.startsWith('0') && digits.length > 9) {
      return digits.substring(1);
    }
    return digits;
  }

  /// Finds an active proxy device by its registered phone number.
  Future<ProxyConfig> connectByPhone(String phone) async {
    final target = _normalizePhone(phone);
    if (target.isEmpty) {
      throw Exception('يرجى إدخال رقم هاتف البوابة.');
    }

    final event = await _db.ref('licenses').once();
    final raw = event.snapshot.value;
    if (raw is! Map) {
      throw Exception('لا توجد بوابات مفعّلة حالياً.');
    }

    for (final entry in raw.entries) {
      if (entry.value is! Map) continue;
      final map = entry.value as Map;
      final status = map['status']?.toString() ?? '';
      final allowed = _normalizePhone(map['allowedPhone']?.toString() ?? '');
      final proxyId = map['proxyId']?.toString() ?? '';

      if (status == 'active' &&
          proxyId.isNotEmpty &&
          allowed.isNotEmpty &&
          allowed == target) {
        final config = ProxyConfig(
          proxyId: proxyId,
          proxyPhone: phone.trim(),
          customerName: map['customerName']?.toString() ?? '',
        );
        await _box.write('sms_proxy_id', config.proxyId);
        await _box.write('sms_proxy_phone', config.proxyPhone);
        await _box.write('sms_proxy_name', config.customerName);
        return config;
      }
    }

    throw Exception('لم يتم العثور على بوابة نشطة مرتبطة بهذا الرقم.');
  }

  Future<void> clearConfig() async {
    await _box.remove('sms_proxy_id');
    await _box.remove('sms_proxy_phone');
    await _box.remove('sms_proxy_name');
  }

  /// Pushes a new SMS request to /sms_queue/{proxyId} with status = 'queued'.
  Future<String> sendSmsRequest({
    required String proxyId,
    required String to,
    required String body,
  }) async {
    final ref = _db.ref('sms_queue/$proxyId').push();
    await ref.set({
      'senderUid': clientId,
      'to': to.trim(),
      'body': body.trim(),
      'status': 'queued',
      'error': null,
      'createdAt': ServerValue.timestamp,
      'updatedAt': ServerValue.timestamp,
    });
    return ref.key ?? '';
  }

  /// Streams messages sent by this client to monitor live status updates.
  Stream<List<SmsClientMessage>> watchMyMessages(String proxyId) {
    return _db
        .ref('sms_queue/$proxyId')
        .orderByChild('senderUid')
        .equalTo(clientId)
        .onValue
        .map((event) {
          final raw = event.snapshot.value;
          if (raw is! Map) return <SmsClientMessage>[];
          final list = raw.entries
              .where((e) => e.value is Map)
              .map(
                (e) => SmsClientMessage.fromMap(
                  e.key.toString(),
                  e.value as Map,
                ),
              )
              .toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }
}
