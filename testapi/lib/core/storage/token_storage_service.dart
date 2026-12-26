import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class TokenStorageService extends GetxService {
  late final GetStorage _box;

  static const String _kAccessToken = 'access_token';
  static const String _kRefreshToken = 'refresh_token';
  static const String _kUserEmail = 'user_email';

  Future<TokenStorageService> init() async {
    await GetStorage.init('ums_auth_box');
    _box = GetStorage('ums_auth_box');
    return this;
  }

  String? get accessToken => _box.read<String>(_kAccessToken);
  String? get refreshToken => _box.read<String>(_kRefreshToken);
  String? get userEmail => _box.read<String>(_kUserEmail);

  bool get isLoggedIn => accessToken != null && accessToken!.isNotEmpty;

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String email,
  }) async {
    await _box.write(_kAccessToken, accessToken);
    await _box.write(_kRefreshToken, refreshToken);
    await _box.write(_kUserEmail, email);
  }

  Future<void> clearSession() async => await _box.erase();
}
