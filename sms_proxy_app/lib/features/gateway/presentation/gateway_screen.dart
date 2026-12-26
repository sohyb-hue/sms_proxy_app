import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../license/presentation/license_admin_controller.dart';
import '../../license/presentation/license_admin_screen.dart';
import '../data/sms_message_model.dart';
import 'gateway_controller.dart';

class GatewayScreen extends GetView<GatewayController> {
  const GatewayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (controller.isAdmin) {
      return _AdminHomeShell(controller: controller);
    }
    return _buildGatewayScaffold();
  }

  Widget _buildGatewayScaffold() {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('بوابة إرسال الرسائل'),
            Text(
              '${controller.proxyId} • ${controller.userEmail}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const Icon(Icons.logout),
            onPressed: controller.logout,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStatusCard(),
            const SizedBox(height: 12),
            _buildCountersRow(),
            const SizedBox(height: 16),
            const Text(
              'سجل الرسائل المباشر',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildLogsList()),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Obx(() {
      final running = controller.isRunning.value;
      final hasPerms = controller.hasPermissions.value;

      return Card(
        elevation: 2,
        color: running ? Colors.green.shade50 : Colors.grey.shade100,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(
                    running ? Icons.cell_tower : Icons.portable_wifi_off,
                    size: 36,
                    color: running ? Colors.green.shade700 : Colors.grey,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          running ? 'البوابة نشطة وتستقبل الطلبات' : 'البوابة متوقفة',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: running
                                ? Colors.green.shade900
                                : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'الترخيص: ${controller.licenseKey} • '
                          'صلاحيات SMS: ${hasPerms ? "ممنوحة" : "غير ممنوحة"}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: controller.toggleGateway,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: running ? Colors.red : Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: Icon(running ? Icons.stop : Icons.play_arrow),
                  label: Text(running ? 'إيقاف البوابة' : 'تشغيل البوابة'),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildCountersRow() {
    return Obx(
      () => Row(
        children: [
          Expanded(
            child: _counterTile(
              'تم الإرسال',
              controller.sentCount.value,
              Colors.green,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _counterTile(
              'فشل الإرسال',
              controller.failedCount.value,
              Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _counterTile(String title, int count, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildLogsList() {
    return Obx(() {
      if (controller.logs.isEmpty) {
        return const Center(
          child: Text(
            'لا توجد رسائل معالجة بعد.\nشغّل البوابة لاستقبال الطلبات تلقائياً.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        );
      }

      return ListView.separated(
        itemCount: controller.logs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final item = controller.logs[index];
          return Card(
            child: ListTile(
              leading: _statusIcon(item.status),
              title: Text(
                item.to,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                item.error != null ? '${item.body}\nخطأ: ${item.error}' : item.body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(
                item.status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _statusColor(item.status),
                ),
              ),
            ),
          );
        },
      );
    });
  }

  Widget _statusIcon(String status) {
    switch (status) {
      case 'sent':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'failed':
        return const Icon(Icons.error, color: Colors.red);
      default:
        return const Icon(Icons.sync, color: Colors.orange);
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'sent':
        return Colors.green;
      case 'failed':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }
}

class _AdminHomeShell extends StatefulWidget {
  final GatewayController controller;

  const _AdminHomeShell({required this.controller});

  @override
  State<_AdminHomeShell> createState() => _AdminHomeShellState();
}

class _AdminHomeShellState extends State<_AdminHomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final adminCtrl = Get.find<LicenseAdminController>();

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          const GatewayScreenBodyOnly(),
          const LicenseAdminScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          setState(() => _index = i);
          if (i == 1) adminCtrl.loadAll();
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.cell_tower),
            label: 'البوابة',
          ),
          NavigationDestination(
            icon: Obx(
              () => Badge(
                isLabelVisible: adminCtrl.pendingCount > 0,
                label: Text('${adminCtrl.pendingCount}'),
                child: const Icon(Icons.admin_panel_settings_outlined),
              ),
            ),
            label: 'الطلبات والتراخيص',
          ),
        ],
      ),
    );
  }
}

class GatewayScreenBodyOnly extends GetView<GatewayController> {
  const GatewayScreenBodyOnly({super.key});

  @override
  Widget build(BuildContext context) {
    return const GatewayScreen()._buildGatewayScaffold();
  }
}
