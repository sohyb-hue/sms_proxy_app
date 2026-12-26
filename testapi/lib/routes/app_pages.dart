import 'package:get/get.dart';
import '../core/network/api_service.dart';
import '../core/network/network_service.dart';
import '../core/storage/token_storage_service.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/categories/data/category_local_source.dart';
import '../features/categories/data/category_repository.dart';
import '../features/categories/presentation/categories_screen.dart';
import '../features/categories/presentation/category_controller.dart';
import '../features/sms_client/data/sms_client_repository.dart';
import '../features/sms_client/presentation/sms_client_controller.dart';
import '../features/sms_client/presentation/sms_client_screen.dart';
import 'auth_guard_middleware.dart';

class AppPages {
  AppPages._();

  static const String initial = '/categories';

  static final List<GetPage> routes = [
    GetPage(
      name: '/login',
      page: () => const LoginScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut<AuthRepository>(
          () => AuthRepository(
            Get.find<ApiService>(),
            Get.find<TokenStorageService>(),
          ),
        );
        Get.lazyPut<AuthController>(
          () => AuthController(
            Get.find<AuthRepository>(),
            Get.find<NetworkService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: '/register',
      page: () => const RegisterScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut<AuthRepository>(
          () => AuthRepository(
            Get.find<ApiService>(),
            Get.find<TokenStorageService>(),
          ),
        );
        Get.lazyPut<AuthController>(
          () => AuthController(
            Get.find<AuthRepository>(),
            Get.find<NetworkService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: '/categories',
      page: () => const CategoriesScreen(),
      middlewares: [AuthGuardMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut<CategoryRepository>(
          () => CategoryRepository(
            Get.find<ApiService>(),
            Get.find<CategoryLocalSource>(),
          ),
        );
        Get.lazyPut<CategoryController>(
          () => CategoryController(
            Get.find<CategoryRepository>(),
            Get.find<TokenStorageService>(),
            Get.find<NetworkService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: '/sms-client',
      page: () => const SmsClientScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut<SmsClientRepository>(() => SmsClientRepository());
        Get.lazyPut<SmsClientController>(
          () => SmsClientController(Get.find<SmsClientRepository>()),
        );
      }),
    ),
  ];
}
