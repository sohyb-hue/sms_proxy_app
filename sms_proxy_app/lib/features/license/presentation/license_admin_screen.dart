import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../data/license_model.dart';
import 'license_admin_controller.dart';

class LicenseAdminScreen extends GetView<LicenseAdminController> {
  const LicenseAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة إدارة التراخيص والأجهزة'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: controller.loadAll,
          ),
        ],
      ),
      floatingActionButton: Obx(() {
        if (!controller.isAdmin || controller.selectedTab.value != 1) {
          return const SizedBox.shrink();
        }
        return FloatingActionButton.extended(
          onPressed: () => _openCreateLicenseDialog(context),
          icon: const Icon(Icons.add),
          label: const Text('إنشاء رمز'),
        );
      }),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!controller.isAdmin) {
          return const Center(
            child: Text('غير مصرح بالدخول إلى لوحة الإدارة.'),
          );
        }

        return Column(
          children: [
            if (controller.isBusy.value) const LinearProgressIndicator(minHeight: 2),
            if (controller.feedbackMessage.value != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: controller.isErrorFeedback.value
                      ? Colors.red.shade50
                      : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  controller.feedbackMessage.value!,
                  style: TextStyle(
                    color: controller.isErrorFeedback.value
                        ? Colors.red.shade900
                        : Colors.green.shade900,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment<int>(
                    value: 0,
                    icon: const Icon(Icons.devices),
                    label: Text(
                      'طلبات الأجهزة (${controller.deviceRequests.length})',
                    ),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    icon: const Icon(Icons.vpn_key),
                    label: Text(
                      'الرموز (${controller.licenseKeys.length})',
                    ),
                  ),
                ],
                selected: {controller.selectedTab.value},
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) controller.selectedTab.value = sel.first;
                },
              ),
            ),
            Expanded(
              child: controller.selectedTab.value == 0
                  ? _buildDeviceRequestsList()
                  : _buildLicensesList(),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildDeviceRequestsList() {
    if (controller.deviceRequests.isEmpty) {
      return const Center(child: Text('لا توجد طلبات أجهزة حالياً.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: controller.deviceRequests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final req = controller.deviceRequests[index];
        final statusLabel = switch (req.status) {
          'approved' => 'مفعّل',
          'suspended' => 'موقوف',
          _ => 'بانتظار الموافقة',
        };
        final statusColor = switch (req.status) {
          'approved' => Colors.green,
          'suspended' => Colors.red,
          _ => Colors.orange,
        };

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        req.customerName.isEmpty ? req.deviceModel : req.customerName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(statusLabel),
                      labelStyle: TextStyle(color: statusColor, fontSize: 12),
                    ),
                  ],
                ),
                Text('الجهاز: ${req.deviceModel} (${req.deviceId})'),
                if (req.customerPhone.isNotEmpty)
                  Text('الهاتف: ${req.customerPhone}'),
                if (req.proxyId.isNotEmpty)
                  Text('معرف البوابة: ${req.proxyId}'),
                if (req.licenseKey.isNotEmpty)
                  Text('رمز التفعيل: ${req.licenseKey}'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _openApproveDialog(context, req),
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(
                        req.status == 'approved'
                            ? 'تعديل التفعيل'
                            : 'موافقة وتفعيل',
                      ),
                    ),
                    if (req.status != 'suspended')
                      OutlinedButton.icon(
                        onPressed: () =>
                            controller.updateDeviceStatus(req, 'suspended'),
                        icon: const Icon(Icons.block, size: 18, color: Colors.red),
                        label: const Text('إيقاف'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLicensesList() {
    if (controller.licenseKeys.isEmpty) {
      return const Center(child: Text('لا توجد رموز تفعيل.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      itemCount: controller.licenseKeys.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = controller.licenseKeys[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.key,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(item.status == 'active' ? 'نشط' : 'موقوف'),
                      labelStyle: TextStyle(
                        color: item.status == 'active' ? Colors.green : Colors.red,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                if (item.customerName.isNotEmpty)
                  Text('العميل: ${item.customerName}'),
                Text('معرف البوابة: ${item.proxyId} • متبقي ${item.remainingDays} يوم'),
                if ((item.boundDeviceId ?? '').isNotEmpty)
                  Text('مرتبط بالجهاز: ${item.boundDeviceId}'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => controller.extendLicense(item, 365),
                      child: const Text('تمديد سنة'),
                    ),
                    if ((item.boundDeviceId ?? '').isNotEmpty)
                      OutlinedButton(
                        onPressed: () => controller.clearLicenseDevice(item),
                        child: const Text('فك ارتباط الجهاز'),
                      ),
                    OutlinedButton(
                      onPressed: () => controller.updateLicenseStatus(
                        item,
                        item.status == 'active' ? 'suspended' : 'active',
                      ),
                      child: Text(item.status == 'active' ? 'إيقاف' : 'تفعيل'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openApproveDialog(BuildContext context, DeviceRequestModel req) {
    final proxyCtrl = TextEditingController(
      text: req.proxyId.isNotEmpty ? req.proxyId : 'proxy_02',
    );
    final daysCtrl = TextEditingController(text: '365');

    Get.dialog(
      AlertDialog(
        title: const Text('الموافقة وتجهيز البوابة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: proxyCtrl,
              decoration: const InputDecoration(
                labelText: 'معرف البوابة (مثال: proxy_02)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: daysCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'مدة الاشتراك بالأيام',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final pid = proxyCtrl.text.trim();
              if (pid.isEmpty) return;
              final days = int.tryParse(daysCtrl.text.trim()) ?? 365;
              Get.back();
              controller.approveDevice(req, proxyId: pid, durationDays: days);
            },
            child: const Text('موافقة وتفعيل'),
          ),
        ],
      ),
    );
  }

  void _openCreateLicenseDialog(BuildContext context) {
    final keyCtrl = TextEditingController();
    final proxyCtrl = TextEditingController(text: 'proxy_02');
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '365');

    Get.dialog(
      AlertDialog(
        title: const Text('إنشاء رمز تفعيل جديد'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'الرمز (اتركه فارغاً للتوليد التلقائي)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: proxyCtrl,
                decoration: const InputDecoration(
                  labelText: 'معرف البوابة (مثال: proxy_02)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم العميل',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'رقم الهاتف المسموح',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: daysCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'المدة بالأيام',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final pid = proxyCtrl.text.trim();
              if (pid.isEmpty) return;
              final days = int.tryParse(daysCtrl.text.trim()) ?? 365;
              Get.back();
              controller.createLicense(
                licenseKey: keyCtrl.text,
                proxyId: pid,
                customerName: nameCtrl.text,
                allowedPhone: phoneCtrl.text,
                durationDays: days,
              );
            },
            child: const Text('إنشاء'),
          ),
        ],
      ),
    );
  }
}
