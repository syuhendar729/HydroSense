import 'dart:async';

import 'package:flutter/foundation.dart';

import 'ble_service.dart';
import 'hydration_controller.dart';

/// Mengelola alur kalibrasi 2 titik (botol kosong dan penuh).
class CalibrationService extends ChangeNotifier {
  CalibrationService({
    required this.ble,
    required this.controller,
    this.onMessage,
    this.onEmptyDone,
  }) {
    _sub = ble.statusMessages.listen(_onStatus);
    ble.addListener(_onBleChanged);
  }

  final BleService ble;
  final HydrationController controller;
  final void Function(String message)? onMessage;
  final VoidCallback? onEmptyDone;

  StreamSubscription<String>? _sub;

  bool busyEmpty = false;
  bool busyFull = false;
  bool emptyDone = false;
  bool fullDone = false;

  void _onBleChanged() {
    if (!ble.isConnected && (busyEmpty || busyFull)) {
      busyEmpty = false;
      busyFull = false;
      notifyListeners();
      onMessage?.call('Koneksi terputus saat kalibrasi');
    }
  }

  void _onStatus(String msg) {
    if (msg == 'TARE_OK') {
      busyEmpty = false;
      emptyDone = true;
      notifyListeners();
      onMessage?.call('Titik kosong terekam');
      onEmptyDone?.call();
    } else if (msg == 'TARE_FAIL') {
      busyEmpty = false;
      notifyListeners();
      onMessage?.call('Gagal merekam titik kosong');
    } else if (msg.startsWith('CAL_OK:')) {
      final parsed = double.tryParse(msg.substring(7));
      final fullMl = (parsed != null && parsed > 0)
          ? parsed
          : HydrationController.bottleCapacityMl;
      controller.setBottleCapacity(fullMl);
      controller.weightGrams = fullMl;
      ble.sendCommand('STATUS');
      busyFull = false;
      fullDone = true;
      notifyListeners();
      onMessage?.call('Titik penuh terekam (${fullMl.round()} ml)');
    } else if (msg == 'CAL_FAIL') {
      busyFull = false;
      notifyListeners();
      onMessage?.call('Gagal merekam titik penuh. Pastikan botol terisi air.');
    }
  }

  Future<void> recordEmpty() async {
    busyEmpty = true;
    notifyListeners();
    if (!await ble.tare()) {
      busyEmpty = false;
      notifyListeners();
      onMessage?.call('Gagal mengirim perintah ke ESP32');
    }
  }

  Future<void> recordFull() async {
    busyFull = true;
    notifyListeners();
    if (!await ble.calibrateFull()) {
      busyFull = false;
      notifyListeners();
      onMessage?.call('Gagal mengirim perintah ke ESP32');
    }
  }

  @override
  void dispose() {
    ble.removeListener(_onBleChanged);
    _sub?.cancel();
    super.dispose();
  }
}
