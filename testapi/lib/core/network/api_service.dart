import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;
import 'api_error_handler.dart';
import 'dio_client.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Generic API Service wrapping [DioClient] for clean, reusable,
/// strongly-typed HTTP operations across all Repositories.
class ApiService extends GetxService {
  final DioClient _client;

  ApiService(this._client);

  Dio get dio => _client.dio;

  /// Generic GET returning a single parsed object [T]
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? parser,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _client.dio.get(
        path,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      return _parseResponse<T>(response.data, parser);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Generic GET returning a strongly-typed [List<T>]
  Future<List<T>> getList<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    required T Function(Map<String, dynamic> json) fromJson,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _client.dio.get(
        path,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      final rawList = response.data is List ? response.data as List : <dynamic>[];
      return rawList
          .map((item) => fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Generic POST returning [T] (supports void / empty responses)
  Future<T> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? parser,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _client.dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      return _parseResponse<T>(response.data, parser);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Generic PUT returning [T] (supports void / empty responses)
  Future<T> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? parser,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _client.dio.put(
        path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      return _parseResponse<T>(response.data, parser);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Generic PATCH returning [T] (supports void / empty responses)
  Future<T> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? parser,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _client.dio.patch(
        path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      return _parseResponse<T>(response.data, parser);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Generic DELETE returning [T] (supports void / empty responses)
  Future<T> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? parser,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _client.dio.delete(
        path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      return _parseResponse<T>(response.data, parser);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  T _parseResponse<T>(dynamic data, T Function(dynamic data)? parser) {
    if (parser != null) return parser(data);
    return data as T;
  }

  ApiException _toApiException(DioException e) {
    if (e.type == DioExceptionType.cancel) {
      throw e; // Let controllers silently ignore cancelled requests
    }
    return ApiException(
      ApiErrorHandler.parse(e),
      statusCode: e.response?.statusCode,
    );
  }
}
