import 'package:get/get.dart';
import '../core/network/network_service.dart';
import '../core/services/device_service.dart';
import '../core/services/sms_sender_service.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/gateway/data/gateway_repository.dart';
import '../features/gateway/presentation/gateway_controller.dart';
import '../features/gateway/presentation/gateway_screen.dart';
import '../features/license/data/license_admin_repository.dart';
import '../features/license/data/license_repository.dart';
import '../features/license/presentation/license_admin_controller.dart';
import '../features/license/presentation/license_admin_screen.dart';
import '../features/license/presentation/license_controller.dart';
import '../features/license/presentation/license_screen.dart';
import 'auth_license_middleware.dart';

class AppPages {
  AppPages._();

  static const String initial = '/gateway';

  static final List<GetPage> routes = [
    GetPage(
      name: '/login',
      page: () => const LoginScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut<AuthController>(
          () => AuthController(
            Get.find<AuthRepository>(),
            Get.find<NetworkService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: '/license',
      page: () => const LicenseScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut<LicenseController>(
          () => LicenseController(
            Get.find<LicenseRepository>(),
            Get.find<AuthRepository>(),
            Get.find<DeviceService>(),
            Get.find<SmsSenderService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: '/admin',
      page: () => const LicenseAdminScreen(),
      middlewares: [AuthLicenseMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut<LicenseAdminRepository>(() => LicenseAdminRepository());
        Get.lazyPut<LicenseAdminController>(
          () => LicenseAdminController(
            Get.find<LicenseAdminRepository>(),
            Get.find<AuthRepository>(),
            Get.find<LicenseRepository>(),
          ),
        );
      }),
    ),
    GetPage(
      name: '/gateway',
      page: () => const GatewayScreen(),
      middlewares: [AuthLicenseMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut<GatewayRepository>(() => GatewayRepository());
        Get.lazyPut<GatewayController>(
          () => GatewayController(
            Get.find<GatewayRepository>(),
            Get.find<AuthRepository>(),
            Get.find<LicenseRepository>(),
            Get.find<SmsSenderService>(),
            Get.find<NetworkService>(),
          ),
        );
        Get.lazyPut<LicenseAdminRepository>(() => LicenseAdminRepository());
        Get.lazyPut<LicenseAdminController>(
          () => LicenseAdminController(
            Get.find<LicenseAdminRepository>(),
            Get.find<AuthRepository>(),
            Get.find<LicenseRepository>(),
          ),
        );
      }),
    ),
  ];
}
