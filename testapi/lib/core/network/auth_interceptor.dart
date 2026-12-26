import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;

import '../constants/api_constants.dart';
import '../storage/token_storage_service.dart';

class AuthInterceptor extends QueuedInterceptor {
  final TokenStorageService _storage;
  final Dio _dio;

  AuthInterceptor(this._storage, this._dio);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _storage.accessToken;
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    options.headers['Accept'] = 'application/json';
    return handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    return handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final path = err.requestOptions.path;
    final isAuthEndpoint =
        path.contains('/login') ||
        path.contains('/register') ||
        path.contains('/refresh');

    if (err.response?.statusCode == 401 && !isAuthEndpoint) {
      final refresh = _storage.refreshToken;
      if (refresh != null && refresh.isNotEmpty) {
        try {
          final refreshDio = Dio(BaseOptions(baseUrl: ApiConstants.baseUrl));
          final res = await refreshDio.post(
            ApiConstants.refresh,
            data: {'refreshToken': refresh},
          );

          final newAccess = res.data['accessToken']?.toString() ?? '';
          final newRefresh = res.data['refreshToken']?.toString() ?? refresh;

          if (newAccess.isNotEmpty) {
            await _storage.saveSession(
              accessToken: newAccess,
              refreshToken: newRefresh,
              email: _storage.userEmail ?? '',
            );
            err.requestOptions.headers['Authorization'] = 'Bearer $newAccess';
            final retryResponse = await _dio.fetch(err.requestOptions);
            return handler.resolve(retryResponse);
          }
        } catch (_) {
          // Refresh failed -> fall through to clear session
        }
      }

      await _storage.clearSession();
      if (Get.currentRoute != '/login') {
        Get.offAllNamed('/login');
      }
    }

    return handler.next(err);
  }
}
