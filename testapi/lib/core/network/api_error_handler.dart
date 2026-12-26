import 'package:dio/dio.dart';

class ApiErrorHandler {
  static String parse(Object error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return 'انتهت مهلة الاتصال بالخادم، يرجى المحاولة مجدداً.';
        case DioExceptionType.connectionError:
          return 'تعذر الاتصال بالخادم، تأكد من اتصالك بالإنترنت.';
        case DioExceptionType.badResponse:
          return _extractServerMessage(error.response);
        case DioExceptionType.cancel:
          return 'تم إلغاء الطلب.';
        default:
          return 'حدث خطأ شبكي غير متوقع.';
      }
    }
    return error.toString();
  }

  static String _extractServerMessage(Response? response) {
    final status = response?.statusCode ?? 0;
    final data = response?.data;

    if (data is Map) {
      // Extract ASP.NET Core HttpValidationProblemDetails errors map
      if (data['errors'] is Map) {
        final errMap = data['errors'] as Map;
        final msgs = errMap.values
            .expand((e) => e is List ? e : [e])
            .map((e) => e.toString())
            .toList();
        if (msgs.isNotEmpty) return msgs.join('\n');
      }
      if (data['detail'] != null) return data['detail'].toString();
      if (data['message'] != null) return data['message'].toString();
      if (data['title'] != null && status == 400) {
        return data['title'].toString();
      }
    }

    if (status == 400) return 'البيانات المدخلة غير صحيحة (400).';
    if (status == 401) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة (401).';
    if (status == 403) return 'ليس لديك صلاحية لتنفيذ هذه العملية (403).';
    if (status == 404) return 'السجل المطلوب غير موجود على الخادم (404).';
    if (status >= 500) return 'خطأ داخلي في الخادم ($status)، حاول لاحقاً.';
    return 'فشل الطلب بكود حالة ($status).';
  }
}
