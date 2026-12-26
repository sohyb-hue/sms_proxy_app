import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'license_controller.dart';

class LicenseScreen extends GetView<LicenseController> {
  const LicenseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () => Get.toNamed('/login'),
          child: const Text('تفعيل بوابة الرسائل'),
        ),
        actions: [
          if (controller.isLoggedIn)
            IconButton(
              tooltip: 'تسجيل الخروج',
              icon: const Icon(Icons.logout),
              onPressed: controller.logout,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStatusCard(),
                const SizedBox(height: 14),
                _buildDeviceCard(),
                const SizedBox(height: 14),
                _buildRequestActivationCard(),
                const SizedBox(height: 14),
                _buildLicenseKeyCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Obx(() {
      final req = controller.deviceRequest.value;
      final isPending = req?.status == 'pending';
      final isSuspended = req?.status == 'suspended';

      final Color bg = isSuspended
          ? Colors.red.shade50
          : (isPending ? Colors.amber.shade50 : Colors.blue.shade50);
      final Color fg = isSuspended
          ? Colors.red.shade900
          : (isPending ? Colors.amber.shade900 : Colors.blue.shade900);
      final IconData icon = isSuspended
          ? Icons.block
          : (isPending ? Icons.hourglass_top_rounded : Icons.phonelink_setup);
      final String title = isSuspended
          ? 'تم إيقاف هذا الجهاز'
          : (isPending
              ? 'بانتظار موافقة الإدارة'
              : 'الجهاز غير مفعّل بعد');
      final String subtitle = isSuspended
          ? 'تم إيقاف صلاحية هذا الجهاز من قبل الإدارة.'
          : (isPending
              ? 'تم إرسال طلبك بنجاح. سيتم فتح البوابة تلقائياً فور موافقة الإدارة.'
              : 'أرسل طلب تفعيل للإدارة أو أدخل رمز التفعيل المخصص لك.');

      return Card(
        color: bg,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: fg, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(subtitle, style: TextStyle(fontSize: 13, color: fg)),
              if (controller.errorMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  controller.errorMessage.value,
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (controller.infoMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  controller.infoMessage.value,
                  style: TextStyle(
                    color: Colors.green.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: controller.isLoading.value
                      ? null
                      : () => controller.refreshStatus(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('تحديث الحالة'),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildDeviceCard() {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.smartphone),
        title: Text(controller.deviceModel),
        subtitle: Text('معرف الجهاز: ${controller.deviceId}'),
        trailing: IconButton(
          tooltip: 'نسخ المعرف',
          icon: const Icon(Icons.copy),
          onPressed: controller.copyDeviceId,
        ),
      ),
    );
  }

  Widget _buildRequestActivationCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '1. طلب تفعيل من الإدارة (عبر البوابة والواتساب)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller.nameController,
              decoration: const InputDecoration(
                labelText: 'الاسم أو اسم النشاط',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller.phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف (اختياري)',
                prefixIcon: Icon(Icons.phone_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Obx(
              () => ElevatedButton.icon(
                onPressed: controller.isRequesting.value
                    ? null
                    : controller.requestActivation,
                icon: controller.isRequesting.value
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_to_mobile),
                label: const Text('إرسال طلب التفعيل'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLicenseKeyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '2. أو التفعيل برمز ترخيص جاهز',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller.keyController,
              decoration: const InputDecoration(
                labelText: 'رمز التفعيل',
                hintText: 'مثال: LIC-PROXY-0001',
                prefixIcon: Icon(Icons.vpn_key_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Obx(
              () => OutlinedButton.icon(
                onPressed: controller.isLoading.value
                    ? null
                    : () => controller.activateLicense(),
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('تفعيل الرمز والمتابعة'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
