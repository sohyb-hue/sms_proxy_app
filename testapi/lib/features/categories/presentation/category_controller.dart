import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Response;
import '../../../core/network/api_error_handler.dart';
import '../../../core/network/network_service.dart';
import '../../../core/storage/token_storage_service.dart';
import '../data/category_model.dart';
import '../data/category_repository.dart';

class CategoryController extends GetxController {
  final CategoryRepository _repo;
  final TokenStorageService _storage;
  final NetworkService _network;

  CategoryController(this._repo, this._storage, this._network);

  final categories = <CategoryModel>[].obs;
  final isLoading = false.obs;
  final isSyncing = false.obs;
  final isSaving = false.obs;
  final isOffline = false.obs;
  final pendingCount = 0.obs;
  final errorMessage = ''.obs;

  CancelToken? _cancelToken;
  Worker? _networkWorker;

  String get currentUserEmail => _storage.userEmail ?? 'مستخدم مسجل';
  String get localEngineName => _repo.localEngineName;

  @override
  void onInit() {
    super.onInit();
    isOffline.value = !_network.isOnline.value;
    _networkWorker = ever<bool>(_network.isOnline, (online) {
      isOffline.value = !online;
      if (online) {
        syncCategories();
      }
    });
    fetchCategories();
  }

  Future<void> _loadLocal() async {
    final localList = await _repo.getLocalAll();
    categories.assignAll(localList);
    pendingCount.value = await _repo.getPendingCount();
  }

  Future<void> fetchCategories() async {
    await _loadLocal();
    if (categories.isEmpty) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      await syncCategories();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> syncCategories() async {
    if (isSyncing.value) return;
    _cancelToken?.cancel('Refresh requested');
    _cancelToken = CancelToken();

    isSyncing.value = true;
    errorMessage.value = '';
    try {
      final result = await _repo.sync(cancelToken: _cancelToken);
      isOffline.value = !result.syncedWithServer;
      if (result.syncedWithServer) {
        _network.markOnline();
      }
      await _loadLocal();

      if (result.syncedWithServer && result.pushedCount > 0) {
        Get.snackbar(
          'تمت المزامنة',
          'تمت مزامنة ${result.pushedCount} تغييرات مع الخادم بنجاح',
          backgroundColor: Colors.green.shade50,
          colorText: Colors.green.shade900,
        );
      }
    } catch (e) {
      if (e is DioException && e.type == DioExceptionType.cancel) return;
      if (categories.isEmpty) {
        errorMessage.value = ApiErrorHandler.parse(e);
      }
    } finally {
      isSyncing.value = false;
    }
  }

  Future<void> createCategory(String name) async {
    if (name.trim().isEmpty) {
      Get.snackbar('تنبيه', 'يرجى إدخال اسم القسم');
      return;
    }
    isSaving.value = true;
    try {
      final synced = await _repo.create(name);
      Get.back();
      await _loadLocal();
      isOffline.value = !synced;
      Get.snackbar(
        synced ? 'تمت الإضافة' : 'تم الحفظ محلياً',
        synced
            ? 'تم إنشاء القسم على الخادم بنجاح'
            : 'أنت غير متصل: تم الحفظ محلياً وستتم المزامنة تلقائياً',
        backgroundColor:
            synced ? Colors.green.shade50 : Colors.amber.shade50,
        colorText: synced ? Colors.green.shade900 : Colors.amber.shade900,
      );
    } catch (e) {
      Get.snackbar(
        'فشل الإضافة',
        ApiErrorHandler.parse(e),
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> editCategory(CategoryModel item, String newName) async {
    if (newName.trim().isEmpty) {
      Get.snackbar('تنبيه', 'يرجى إدخال اسم القسم الجديد');
      return;
    }
    isSaving.value = true;
    try {
      final updated = CategoryModel(
        localId: item.localId,
        id: item.id,
        name: newName.trim(),
        createAt: item.createAt,
        syncStatus: item.syncStatus,
      );
      final synced = await _repo.update(updated);
      Get.back();
      await _loadLocal();
      isOffline.value = !synced;
      Get.snackbar(
        synced ? 'تم التحديث' : 'تم التحديث محلياً',
        synced
            ? 'تم تعديل القسم بنجاح'
            : 'أنت غير متصل: تم التحديث محلياً وستتم المزامنة تلقائياً',
        backgroundColor:
            synced ? Colors.green.shade50 : Colors.amber.shade50,
        colorText: synced ? Colors.green.shade900 : Colors.amber.shade900,
      );
    } catch (e) {
      Get.snackbar(
        'فشل التعديل',
        ApiErrorHandler.parse(e),
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> removeLocalOnly(CategoryModel item) async {
    await _repo.deleteLocalOnly(item);
    await _loadLocal();
    Get.snackbar(
      'تمت الإزالة من الهاتف',
      'تمت إزالة "${item.name}" محلياً. سيتم استرجاعه عند التحديث من الخادم.',
      backgroundColor: Colors.blue.shade50,
      colorText: Colors.blue.shade900,
    );
  }

  Future<void> removeCategory(CategoryModel item) async {
    try {
      final synced = await _repo.delete(item);
      await _loadLocal();
      isOffline.value = !synced;
      Get.snackbar(
        synced ? 'تم الحذف' : 'تم الحذف محلياً',
        synced
            ? 'تم حذف القسم "${item.name}" بنجاح'
            : 'أنت غير متصل: سيتم الحذف من الخادم عند عودة الاتصال',
        backgroundColor:
            synced ? Colors.orange.shade50 : Colors.amber.shade50,
        colorText: synced ? Colors.orange.shade900 : Colors.amber.shade900,
      );
    } catch (e) {
      Get.snackbar(
        'فشل الحذف',
        ApiErrorHandler.parse(e),
        backgroundColor: Colors.red.shade50,
        colorText: Colors.red.shade900,
      );
    }
  }

  Future<void> logout() async {
    await _repo.clearLocal();
    await _storage.clearSession();
    Get.offAllNamed('/login');
  }

  @override
  void onClose() {
    _cancelToken?.cancel('Controller closed');
    _networkWorker?.dispose();
    super.onClose();
  }
}
