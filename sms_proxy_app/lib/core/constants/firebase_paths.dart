class FirebasePaths {
  FirebasePaths._();

  static const String licenses = 'licenses';
  static const String users = 'users';
  static const String deviceRequests = 'device_requests';
  static const String smsQueue = 'sms_queue';

  static String license(String key) => '$licenses/$key';
  static String user(String uid) => '$users/$uid';
  static String deviceRequest(String deviceId) => '$deviceRequests/$deviceId';
  static String proxyQueue(String proxyId) => '$smsQueue/$proxyId';
  static String smsMessage(String proxyId, String msgId) =>
      '$smsQueue/$proxyId/$msgId';
}
