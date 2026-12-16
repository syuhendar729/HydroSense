import 'package:flutter/material.dart';

import '../services/ble_service.dart';
import '../services/hydration_controller.dart';
import '../widgets/banners.dart';
import '../widgets/hydro_widgets.dart';
import '../widgets/raw_log_panel.dart';
import 'connect_screen.dart';
import 'history_screen.dart';
import 'reminder_screen.dart';
import 'reset_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller, required this.ble});

  final HydrationController controller;
  final BleService ble;

  void _open(BuildContext context, Widget page) {
    Navigator.pop(context); // tutup drawer
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HydroSense'),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text('HydroSense',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('History Minum'),
                onTap: () =>
                    _open(context, HistoryScreen(controller: controller)),
              ),
              ListTile(
                leading: const Icon(Icons.bluetooth),
                title: const Text('Connect'),
                onTap: () => _open(
                    context, ConnectScreen(controller: controller, ble: ble)),
              ),
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Reminder'),
                onTap: () =>
                    _open(context, ReminderScreen(controller: controller)),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.restart_alt),
                title: const Text('Reset Data'),
                onTap: () => _open(
                    context, ResetScreen(controller: controller, ble: ble)),
              ),
            ],
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([controller, ble]),
        builder: (context, _) => _Body(
          controller: controller,
          ble: ble,
          onConnect: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ConnectScreen(controller: controller, ble: ble),
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.controller,
    required this.ble,
    required this.onConnect,
  });

  final HydrationController controller;
  final BleService ble;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final remaining = controller.remainingMl;
    final fraction = (remaining ?? 0) / HydrationController.bottleCapacityMl;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (ble.bluetoothIssue != BluetoothIssue.none)
          BluetoothBanner(ble: ble)
        else if (!ble.isConnected)
          InfoBanner(
            icon: Icons.bluetooth_searching,
            tone: BannerTone.info,
            title: ble.message,
            actionLabel: 'Connect',
            onAction: onConnect,
          ),
        if (ble.isConnected && controller.sensorError)
          const InfoBanner(
            icon: Icons.error_outline,
            tone: BannerTone.error,
            title: 'Sensor timbangan tidak merespons',
            subtitle: 'Cek kabel HX711 pada ESP32.',
          ),
        const SizedBox(height: 4),
        StatusCard(
          status: controller.status,
          averagePerHour: controller.averagePerHour,
        ),
        const SizedBox(height: 28),
        // Botol tepat di tengah: sisi kiri (baterai) dan kanan (meteran)
        // sama lebar lewat Expanded.
        SizedBox(
          height: BottleView.bodyHeight + BottleView.shadowExtra,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 250,
                height: 250,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0xFFE8F2FF), Color(0x00E8F2FF)],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.only(
                            right: 6, bottom: BottleView.shadowExtra + 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: BatteryIndicator(percent: controller.battery),
                        ),
                      ),
                    ),
                  ),
                  BottleView(fraction: fraction),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: LevelMeter(
                          fraction: fraction,
                          maxMl: HydrationController.bottleCapacityMl,
                          remainingMl: remaining,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        RawBleLogPanel(ble: ble),
      ],
    );
  }
}
