import 'package:device_info_plus/device_info_plus.dart';
import 'package:get/get.dart';

/// Provides a safe, stable device identifier for license & activation requests.
class DeviceService extends GetxService {
  late final String deviceId;
  late final String deviceModel;

  Future<DeviceService> init() async {
    final plugin = DeviceInfoPlugin();
    final android = await plugin.androidInfo;
    // Sanitize characters disallowed in RTDB keys (. # $ [ ] /)
    deviceId = android.id.replaceAll(RegExp(r'[.#$\[\]/]'), '_');
    deviceModel = '${android.manufacturer} ${android.model}';
    return this;
  }
}
