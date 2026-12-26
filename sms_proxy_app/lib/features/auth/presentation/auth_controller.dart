import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
      Get.offAllNamed('/license');
    } on FirebaseAuthException catch (e) {
      final msg = switch (e.code) {
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
        'network-request-failed' => 'تعذر الاتصال بالخادم، تحقق من الإنترنت.',
        _ => 'تعذر تسجيل الدخول، يرجى المحاولة مجدداً.',
      };
      Get.snackbar(
        'فشل تسجيل الدخول',
        msg,
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    } catch (e) {
      Get.snackbar(
        'فشل تسجيل الدخول',
        e.toString().replaceFirst('Exception: ', ''),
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
