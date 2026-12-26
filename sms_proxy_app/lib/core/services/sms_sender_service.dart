import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Sends SMS messages using the native Android SmsManager via MethodChannel.
class SmsSenderService extends GetxService {
  static const _channel = MethodChannel('com.sms_proxy/sms');

  Future<void> sendSms({required String to, required String body}) async {
    try {
      await _channel.invokeMethod<bool>('sendSms', {
        'to': to.trim(),
        'body': body,
      });
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'فشل إرسال الرسالة من الجهاز (${e.code})');
    }
  }

  Future<void> openWhatsApp({
    required String phone,
    required String message,
  }) async {
    try {
      await _channel.invokeMethod<bool>('openWhatsApp', {
        'phone': phone.trim(),
        'message': message,
      });
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'تعذر فتح تطبيق واتساب');
    }
  }
}
