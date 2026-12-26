import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'core/network/network_service.dart';
import 'core/services/device_service.dart';
import 'core/services/sms_sender_service.dart';
import 'core/widgets/global_connection_banner.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/license/data/license_repository.dart';
import 'firebase_options.dart';
import 'routes/app_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1) Initialize local storage & Firebase
  await GetStorage.init();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 2) Register core global services
  await Get.putAsync<NetworkService>(
    () => NetworkService().init(),
    permanent: true,
  );
  final deviceService = await Get.putAsync<DeviceService>(
    () => DeviceService().init(),
    permanent: true,
  );
  Get.put<SmsSenderService>(SmsSenderService(), permanent: true);

  // 3) Register shared repositories used by middleware & multiple features
  Get.put<AuthRepository>(AuthRepository(), permanent: true);
  Get.put<LicenseRepository>(
    LicenseRepository(deviceService),
    permanent: true,
  );

  runApp(const SmsProxyApp());
}

class SmsProxyApp extends StatelessWidget {
  const SmsProxyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'بوابة الرسائل الذكية',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'YE'),
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF02569B),
        useMaterial3: true,
      ),
      initialRoute: AppPages.initial,
      getPages: AppPages.routes,
      builder: (context, child) {
        return Column(
          children: [
            const GlobalConnectionBanner(),
            Expanded(child: child ?? const SizedBox.shrink()),
          ],
        );
      },
    );
  }
}
