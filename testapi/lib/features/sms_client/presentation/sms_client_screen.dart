import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'sms_client_controller.dart';

class SmsClientScreen extends GetView<SmsClientController> {
  const SmsClientScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إرسال الرسائل عبر البوابة'),
        actions: [
          IconButton(
            tooltip: 'صفحة الأقسام',
            icon: const Icon(Icons.category_outlined),
            onPressed: () => Get.offAllNamed('/categories'),
          ),
          Obx(
            () => controller.activeConfig.value != null
                ? IconButton(
                    tooltip: 'تغيير رقم البوابة',
                    icon: const Icon(Icons.settings_phone),
                    onPressed: controller.disconnectProxy,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.activeConfig.value == null) {
          return _buildSetupCard();
        }
        return _buildSenderBody();
      }),
    );
  }

  Widget _buildSetupCard() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.phonelink_ring, size: 48, color: Colors.blue),
                const SizedBox(height: 10),
                const Text(
                  'ربط بوابة الإرسال',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'أدخل رقم الهاتف المرتبط بجهاز البوابة المفعّل فقط',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller.proxyPhoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم هاتف البوابة',
                    hintText: 'مثال: 770000001 أو +967770000001',
                    prefixIcon: Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Obx(
                  () => ElevatedButton.icon(
                    onPressed: controller.isConnecting.value
                        ? null
                        : controller.connectByPhone,
                    icon: controller.isConnecting.value
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.link),
                    label: const Text('حفظ والربط بالبوابة'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSenderBody() {
    final config = controller.activeConfig.value!;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: Colors.green.shade50,
            child: ListTile(
              leading: Icon(Icons.check_circle, color: Colors.green.shade700),
              title: Text(
                config.customerName.isNotEmpty
                    ? 'البوابة: ${config.customerName}'
                    : 'البوابة: ${config.proxyId}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('رقم البوابة: ${config.proxyPhone}'),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller.phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'رقم المستلم',
                      hintText: '+96777xxxxxxx',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: controller.bodyController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'نص الرسالة',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Obx(
                    () => ElevatedButton.icon(
                      onPressed: controller.isSending.value
                          ? null
                          : controller.sendSms,
                      icon: controller.isSending.value
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                      label: const Text('إرسال الرسالة'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'حالة الرسائل المرسلة (مباشر)',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Obx(() {
              if (controller.messages.isEmpty) {
                return const Center(
                  child: Text(
                    'لم ترسل أي رسائل بعد.',
                    style: TextStyle(color: Colors.grey),
                  ),
                );
              }
              return ListView.separated(
                itemCount: controller.messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final msg = controller.messages[index];
                  return Card(
                    child: ListTile(
                      leading: _statusIcon(msg.status),
                      title: Text(
                        msg.to,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        msg.error != null
                            ? '${msg.body}\nخطأ: ${msg.error}'
                            : msg.body,
                      ),
                      trailing: Text(
                        msg.status,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _statusColor(msg.status),
                        ),
                      ),
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _statusIcon(String status) {
    switch (status) {
      case 'sent':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'failed':
        return const Icon(Icons.error, color: Colors.red);
      case 'processing':
        return const Icon(Icons.sync, color: Colors.blue);
      default:
        return const Icon(Icons.schedule, color: Colors.orange);
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'sent':
        return Colors.green;
      case 'failed':
        return Colors.red;
      case 'processing':
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }
}
