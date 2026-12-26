import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:get_storage/get_storage.dart';
import '../../../core/constants/firebase_paths.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _db = FirebaseDatabase.instance;
  final GetStorage _box = GetStorage();

  User? get currentUser => _auth.currentUser;
  String? get savedProxyId => _box.read<String>('proxyId');
  String? get savedLicenseKey => _box.read<String>('licenseKey');
  bool get isAdmin => _box.read<bool>('isAdmin') ?? false;

  Future<void> login(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user?.uid;
    if (uid == null) {
      throw Exception('تعذر التحقق من حساب المستخدم.');
    }

    final event = await _db.ref(FirebasePaths.user(uid)).once();
    final snapshot = event.snapshot;
    if (!snapshot.exists || snapshot.value is! Map) {
      await _auth.signOut();
      throw Exception('بيانات الحساب غير مسجلة في النظام.');
    }

    final data = Map<String, dynamic>.from(snapshot.value as Map);
    final role = data['role']?.toString() ?? '';
    final isAdminAccount = role == 'admin' || data['isAdmin'] == true;
    if (role != 'proxy' && !isAdminAccount) {
      await _auth.signOut();
      throw Exception('هذا الحساب غير مصرح له بتشغيل البوابة.');
    }

    final proxyId = data['proxyId']?.toString() ?? '';
    final licenseKey = data['licenseKey']?.toString() ?? '';
    if (proxyId.isEmpty) {
      await _auth.signOut();
      throw Exception('لا يوجد معرف بوابة مرتبط بهذا الحساب.');
    }

    await _box.write('isAdmin', isAdminAccount);
    await _box.write('proxyId', proxyId);
    if (licenseKey.isNotEmpty) {
      await _box.write('licenseKey', licenseKey);
    }
  }

  Future<void> logout() async {
    await _box.remove('isAdmin');
    await _box.remove('proxyId');
    await _box.remove('licenseKey');
    await _box.remove('licenseValid');
    await _auth.signOut();
  }
}
