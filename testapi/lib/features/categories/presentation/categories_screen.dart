import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/database/app_database.dart';
import '../data/category_model.dart';
import 'category_controller.dart';

class CategoriesScreen extends GetView<CategoryController> {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('إدارة الأقسام (Categories API)'),
            Text(
              '${controller.currentUserEmail} • ${controller.localEngineName}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'اختبار إرسال SMS',
            icon: const Icon(Icons.sms_outlined),
            onPressed: () => Get.toNamed('/sms-client'),
          ),
          Obx(
            () => IconButton(
              tooltip: 'مزامنة وتحديث',
              icon: controller.isSyncing.value
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              onPressed:
                  controller.isSyncing.value ? null : controller.syncCategories,
            ),
          ),
          IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const Icon(Icons.logout),
            onPressed: controller.logout,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('قسم جديد'),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.errorMessage.isNotEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 56, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(
                    controller.errorMessage.value,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: controller.fetchCategories,
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          );
        }

        if (controller.categories.isEmpty) {
          return const Center(
            child: Text('لا توجد أقسام مضافة حالياً. اضغط (+ قسم جديد) للإضافة'),
          );
        }

        final syncedCount =
            controller.categories.where((c) => c.isSynced).length;
        final unsyncedCount = controller.pendingCount.value;
        final hasIssues = controller.isOffline.value || unsyncedCount > 0;

        return Column(
          children: [
            Container(
              width: double.infinity,
              color: hasIssues ? Colors.amber.shade100 : Colors.green.shade50,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              child: Row(
                children: [
                  Icon(
                    controller.isOffline.value
                        ? Icons.cloud_off
                        : (unsyncedCount > 0
                            ? Icons.cloud_upload_outlined
                            : Icons.cloud_done),
                    size: 18,
                    color: hasIssues
                        ? Colors.amber.shade900
                        : Colors.green.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.isOffline.value
                          ? 'غير متصل • متزامن: $syncedCount | غير متزامن: $unsyncedCount'
                          : (unsyncedCount > 0
                              ? 'متصل • متزامن: $syncedCount | بانتظار المزامنة: $unsyncedCount'
                              : 'متصل • جميع الأقسام متزامنة مع الخادم ($syncedCount)'),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: hasIssues
                            ? Colors.amber.shade900
                            : Colors.green.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (hasIssues && !controller.isSyncing.value)
                    TextButton.icon(
                      onPressed: controller.syncCategories,
                      icon: const Icon(Icons.sync, size: 16),
                      label: const Text('مزامنة'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: controller.fetchCategories,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                  itemCount: controller.categories.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final cat = controller.categories[i];
                    final formattedDate =
                        cat.createAt.toLocal().toString().substring(0, 16);
                    return Card(
                      elevation: 1,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: cat.isSynced
                              ? Colors.green.shade100
                              : Colors.amber.shade100,
                          child: cat.id == 0
                              ? Icon(
                                  Icons.schedule,
                                  size: 20,
                                  color: Colors.amber.shade900,
                                )
                              : Text(
                                  '${cat.id}',
                                  style: TextStyle(
                                    color: cat.isSynced
                                        ? Colors.green.shade900
                                        : Colors.amber.shade900,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                        title: Text(
                          cat.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('تاريخ الإنشاء: $formattedDate'),
                            const SizedBox(height: 4),
                            _buildSyncBadge(cat),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'تعديل القسم',
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () =>
                                  _showCategoryDialog(context, existing: cat),
                            ),
                            IconButton(
                              tooltip: 'حذف القسم',
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _confirmDelete(cat),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  void _showCategoryDialog(BuildContext context, {CategoryModel? existing}) {
    final textCtrl = TextEditingController(text: existing?.name ?? '');
    final isEdit = existing != null;

    Get.dialog(
      AlertDialog(
        title: Text(isEdit ? 'تعديل القسم #${existing.id}' : 'إضافة قسم جديد'),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'اسم القسم (Category Name)',
            hintText: 'مثال: إلكترونيات، ملابس، كتب...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('إلغاء'),
          ),
          Obx(
            () => ElevatedButton(
              onPressed: controller.isSaving.value
                  ? null
                  : () {
                      if (isEdit) {
                        controller.editCategory(existing, textCtrl.text);
                      } else {
                        controller.createCategory(textCtrl.text);
                      }
                    },
              child: controller.isSaving.value
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isEdit ? 'حفظ التعديل' : 'إضافة'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncBadge(CategoryModel cat) {
    final String label;
    final IconData icon;
    final Color bg;
    final Color fg;

    switch (cat.syncStatus) {
      case SyncStatus.pendingCreate:
        label = 'غير متزامن (جديد محلي)';
        icon = Icons.cloud_upload_outlined;
        bg = Colors.amber.shade50;
        fg = Colors.amber.shade900;
        break;
      case SyncStatus.pendingUpdate:
        label = 'غير متزامن (تعديل معلق)';
        icon = Icons.edit_note;
        bg = Colors.blue.shade50;
        fg = Colors.blue.shade900;
        break;
      default:
        label = 'متزامن مع الخادم';
        icon = Icons.cloud_done_outlined;
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(CategoryModel cat) {
    Get.dialog(
      AlertDialog(
        title: const Text('حذف القسم'),
        content: Text(
          'كيف تريد حذف القسم "${cat.name}"؟\n\n'
          '• إزالة من الهاتف فقط: يحذفه محلياً وسيعود عند التحديث من الخادم.\n'
          '• حذف نهائي: يحذفه من الخادم والهاتف.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('إلغاء'),
          ),
          if (cat.id != 0)
            OutlinedButton(
              onPressed: () {
                Get.back();
                controller.removeLocalOnly(cat);
              },
              child: const Text('إزالة من الهاتف فقط'),
            ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Get.back();
              controller.removeCategory(cat);
            },
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
  }
}
