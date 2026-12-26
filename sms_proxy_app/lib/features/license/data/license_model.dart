class LicenseModel {
  final String key;
  final String status;
  final String type;
  final bool isAdmin;
  final String proxyId;
  final String customerName;
  final String allowedPhone;
  final String? assignedUid;
  final String? boundDeviceId;
  final int expiresAt;
  final int createdAt;

  LicenseModel({
    required this.key,
    required this.status,
    required this.type,
    this.isAdmin = false,
    this.proxyId = 'proxy_01',
    this.customerName = '',
    this.allowedPhone = '',
    this.assignedUid,
    this.boundDeviceId,
    required this.expiresAt,
    this.createdAt = 0,
  });

  bool get isExpired =>
      expiresAt > 0 && DateTime.now().millisecondsSinceEpoch >= expiresAt;

  bool get supportsProxy => type == 'proxy' || type == 'both';

  bool get isActive => status == 'active' && !isExpired && supportsProxy;

  int get remainingDays {
    if (expiresAt <= 0) return 0;
    final diff = expiresAt - DateTime.now().millisecondsSinceEpoch;
    if (diff <= 0) return 0;
    return (diff / Duration.millisecondsPerDay).ceil();
  }

  factory LicenseModel.fromMap(String key, Map<dynamic, dynamic> map) {
    return LicenseModel(
      key: key,
      status: map['status']?.toString() ?? 'inactive',
      type: map['type']?.toString() ?? 'proxy',
      isAdmin: map['isAdmin'] == true,
      proxyId: map['proxyId']?.toString() ?? 'proxy_01',
      customerName: map['customerName']?.toString() ?? '',
      allowedPhone: map['allowedPhone']?.toString() ?? '',
      assignedUid: map['assignedUid']?.toString(),
      boundDeviceId: map['boundDeviceId']?.toString(),
      expiresAt: (map['expiresAt'] as num?)?.toInt() ?? 0,
      createdAt: (map['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class DeviceRequestModel {
  final String deviceId;
  final String deviceModel;
  final String customerName;
  final String customerPhone;
  final String status; // pending, approved, suspended
  final String proxyId;
  final String licenseKey;
  final int expiresAt;
  final int createdAt;
  final int updatedAt;

  DeviceRequestModel({
    required this.deviceId,
    required this.deviceModel,
    required this.customerName,
    required this.customerPhone,
    required this.status,
    this.proxyId = '',
    this.licenseKey = '',
    this.expiresAt = 0,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  bool get isExpired =>
      expiresAt > 0 && DateTime.now().millisecondsSinceEpoch >= expiresAt;

  bool get isApproved =>
      status == 'approved' && !isExpired && proxyId.isNotEmpty;

  factory DeviceRequestModel.fromMap(
    String deviceId,
    Map<dynamic, dynamic> map,
  ) {
    return DeviceRequestModel(
      deviceId: deviceId,
      deviceModel: map['deviceModel']?.toString() ?? '',
      customerName: map['customerName']?.toString() ?? '',
      customerPhone: map['customerPhone']?.toString() ?? '',
      status: map['status']?.toString() ?? 'pending',
      proxyId: map['proxyId']?.toString() ?? '',
      licenseKey: map['licenseKey']?.toString() ?? '',
      expiresAt: (map['expiresAt'] as num?)?.toInt() ?? 0,
      createdAt: (map['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
