import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_service.dart';
import '../../../core/storage/token_storage_service.dart';
import 'auth_models.dart';

class AuthRepository {
  final ApiService _api;
  final TokenStorageService _storage;

  AuthRepository(this._api, this._storage);

  Future<void> register(String email, String password) async {
    final body = AuthRequestModel(email: email, password: password).toJson();
    await _api.post<void>(
      ApiConstants.register,
      data: body,
      parser: (_) {},
    );
  }

  Future<AccessTokenResponse> login(String email, String password) async {
    final body = AuthRequestModel(email: email, password: password).toJson();
    final tokenObj = await _api.post<AccessTokenResponse>(
      ApiConstants.login,
      queryParameters: {
        'useCookies': false,
        'useSessionCookies': false,
      },
      data: body,
      parser: (data) =>
          AccessTokenResponse.fromJson(data as Map<String, dynamic>),
    );

    await _storage.saveSession(
      accessToken: tokenObj.accessToken,
      refreshToken: tokenObj.refreshToken,
      email: email.trim(),
    );

    return tokenObj;
  }

  Future<void> logout() async => await _storage.clearSession();
}
