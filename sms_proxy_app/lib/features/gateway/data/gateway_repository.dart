import 'package:firebase_database/firebase_database.dart';
import '../../../core/constants/firebase_paths.dart';
import 'sms_message_model.dart';

class GatewayRepository {
  final FirebaseDatabase _db = FirebaseDatabase.instance;

  /// Streams newly queued SMS requests for this proxyId.
  Stream<SmsMessageModel> watchQueuedMessages(String proxyId) {
    return _db
        .ref(FirebasePaths.proxyQueue(proxyId))
        .orderByChild('status')
        .equalTo('queued')
        .onChildAdded
        .where((event) => event.snapshot.value is Map)
        .map(
          (event) => SmsMessageModel.fromMap(
            event.snapshot.key ?? '',
            event.snapshot.value as Map,
          ),
        );
  }

  /// Atomically claims a 'queued' message -> 'processing' to prevent duplicates.
  Future<bool> claimMessage(String proxyId, String msgId) async {
    final ref = _db.ref(FirebasePaths.smsMessage(proxyId, msgId));
    final result = await ref.runTransaction((current) {
      if (current is! Map) return Transaction.abort();
      final map = Map<String, dynamic>.from(current);
      if (map['status'] != 'queued') return Transaction.abort();
      map['status'] = 'processing';
      map['updatedAt'] = ServerValue.timestamp;
      return Transaction.success(map);
    });
    return result.committed;
  }

  Future<void> markSent(String proxyId, String msgId) {
    return _db.ref(FirebasePaths.smsMessage(proxyId, msgId)).update({
      'status': 'sent',
      'error': null,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Future<void> markFailed(String proxyId, String msgId, String error) {
    return _db.ref(FirebasePaths.smsMessage(proxyId, msgId)).update({
      'status': 'failed',
      'error': error,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Future<void> setOnlineStatus(String uid, bool online) async {
    final userRef = _db.ref(FirebasePaths.user(uid));
    if (online) {
      await userRef.onDisconnect().update({'online': false});
    } else {
      await userRef.onDisconnect().cancel();
    }
    await userRef.update({
      'online': online,
      'lastHeartbeat': ServerValue.timestamp,
    });
  }

  Future<void> sendHeartbeat(String uid) {
    return _db.ref(FirebasePaths.user(uid)).update({
      'online': true,
      'lastHeartbeat': ServerValue.timestamp,
    });
  }
}
