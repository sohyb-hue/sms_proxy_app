import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/network/api_error_handler.dart';
import '../../../core/network/network_service.dart';
import '../data/auth_repository.dart';

class AuthController extends GetxController {
  final AuthRepository _repo;
  final NetworkService _network;
  AuthController(this._repo, this._network);

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final isLoading = false.obs;
  final obscurePassword = true.obs;

  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (!GetUtils.isEmail(email) || password.isEmpty) {
      Get.snackbar('تنبيه', 'يرجى إدخال بريد إلكتروني صحيح وكلمة المرور');
      return;
    }

    isLoading.value = true;
    try {
      await _repo.login(email, password);
      _network.markOnline();
      Get.snackbar(
        'نجاح',
        'تم تسجيل الدخول بنجاح',
        backgroundColor: Colors.green.shade50,
        colorText: Colors.green.shade900,
      );
      Get.offAllNamed('/categories');
    } catch (e) {
      Get.snackbar(
        'فشل تسجيل الدخول',
        ApiErrorHandler.parse(e),
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> register() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (!GetUtils.isEmail(email) || password.length < 6) {
      Get.snackbar(
        'تنبيه',
        'يرجى إدخال بريد إلكتروني صحيح وكلمة مرور قوية (مثال: Pass@123)',
      );
      return;
    }

    isLoading.value = true;
    try {
      await _repo.register(email, password);
      // Auto-login immediately after successful registration
      await _repo.login(email, password);
      _network.markOnline();
      Get.snackbar(
        'مرحباً بك',
        'تم إنشاء الحساب وتسجيل الدخول بنجاح!',
        backgroundColor: Colors.green.shade50,
        colorText: Colors.green.shade900,
      );
      Get.offAllNamed('/categories');
    } catch (e) {
      Get.snackbar(
        'فشل إنشاء الحساب',
        ApiErrorHandler.parse(e),
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
