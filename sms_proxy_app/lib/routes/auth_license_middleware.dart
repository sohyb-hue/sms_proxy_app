import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../features/license/data/license_repository.dart';

class AuthLicenseMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final license = Get.find<LicenseRepository>();
    if (!license.isLocallyMarkedValid && route != '/license') {
      return const RouteSettings(name: '/license');
    }
    return null;
  }
}
