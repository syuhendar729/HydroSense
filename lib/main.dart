import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/starting_screen.dart';
import 'services/app_setup_service.dart';
import 'services/ble_service.dart';
import 'services/hydration_controller.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notifications = NotificationService();
  final controller = HydrationController(notifications);
  final ble = BleService();
  ble.readings.listen(controller.onReading);
  ble.events.listen(controller.onEvent);
  ble.connectionEvents.listen((e) {
    if (e.connected) {
      notifications.showConnection(
        'HydroSense terhubung',
        'Botol ${e.deviceName ?? 'HydroSense'} siap memantau minummu.',
      );
    } else {
      notifications.showConnection(
        'Koneksi HydroSense terputus',
        e.bluetoothOff
            ? 'Bluetooth HP mati. Nyalakan Bluetooth agar tersambung kembali.'
            : 'Pastikan botol dekat dengan HP. Aplikasi akan mencoba '
                  'menyambung ulang.',
      );
    }
  });

  final onboarded = await AppSetupService().isOnboarded();

  await controller.init();
  runApp(HydroSenseApp(
    controller: controller,
    ble: ble,
    showGetStarted: !onboarded,
  ));
  ble.init(); // minta izin Bluetooth + sambung otomatis ke perangkat terakhir
}

class HydroSenseApp extends StatelessWidget {
  const HydroSenseApp({
    super.key,
    required this.controller,
    required this.ble,
    this.showGetStarted = false,
  });

  final HydrationController controller;
  final BleService ble;
  final bool showGetStarted;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HydroSense',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
      ),
      home: showGetStarted
          ? StartingScreen(controller: controller, ble: ble)
          : HomeScreen(controller: controller, ble: ble),
    );
  }
}
