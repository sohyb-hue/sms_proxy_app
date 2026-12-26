import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/database/app_database.dart';
import 'core/network/api_service.dart';
import 'core/network/dio_client.dart';
import 'core/network/network_service.dart';
import 'core/storage/token_storage_service.dart';
import 'core/widgets/global_connection_banner.dart';
import 'features/categories/data/category_local_source.dart';
import 'features/categories/data/drift_category_local_source.dart';
import 'features/categories/data/hive_category_local_source.dart';
import 'firebase_options.dart';
import 'routes/app_pages.dart';

/// Teaching toggle: set `true` for Hive (NoSQL) or `false` for Drift (SQLite).
const bool useHiveStorage = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 0) Initialize Firebase (sms-proxy-app-b9d4f) for SMS Proxy Client testing
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 1) Initialize GetStorage (default box for SmsClientRepository + Token Vault)
  await GetStorage.init();
  final storage = await Get.putAsync<TokenStorageService>(
    () => TokenStorageService().init(),
    permanent: true,
  );

  // 2) Register Singleton DioClient with AuthInterceptor
  final dioClient = Get.put<DioClient>(DioClient(storage), permanent: true);

  // 3) Register Generic ApiService on top of DioClient
  Get.put<ApiService>(ApiService(dioClient), permanent: true);

  // 4) Register Global Network Connectivity & Viability Service
  await Get.putAsync<NetworkService>(
    () => NetworkService().init(),
    permanent: true,
  );

  // 5) Initialize & register local offline storage (Drift SQLite or Hive NoSQL)
  if (useHiveStorage) {
    await Hive.initFlutter();
    final box = await Hive.openBox('categories_box');
    Get.put<CategoryLocalSource>(HiveCategoryLocalSource(box), permanent: true);
  } else {
    final db = Get.put<AppDatabase>(AppDatabase(), permanent: true);
    Get.put<CategoryLocalSource>(DriftCategoryLocalSource(db), permanent: true);
  }

  runApp(const UmsCategoriesApiApp());
}

class UmsCategoriesApiApp extends StatelessWidget {
  const UmsCategoriesApiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'UMS Categories REST API',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'YE'),
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF02569B),
        useMaterial3: true,
      ),
      // Launch SMS Proxy Client test page directly (change back to AppPages.initial for Categories)
      initialRoute: '/sms-client',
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
