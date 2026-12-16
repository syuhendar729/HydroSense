import 'dart:async';

import 'package:flutter/foundation.dart';

import 'ble_service.dart';
import 'hydration_controller.dart';

/// Mengelola alur kalibrasi 2 titik (kosong & penuh) antara BLE dan aplikasi.
class CalibrationService extends ChangeNotifier {
  CalibrationService({
    required this.ble,
    required this.controller,
    this.onMessage,
    this.onEmptyDone,
  }) {
    _sub = ble.statusMessages.listen(_onStatus);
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
    } else if (msg == 'CAL_OK') {
      controller.setBottleCapacity(HydrationController.bottleCapacityMl);
      ble.sendCommand('STATUS');
      busyFull = false;
      fullDone = true;
      notifyListeners();
      onMessage?.call('Titik penuh terekam');
    } else if (msg == 'CAL_FAIL') {
      busyFull = false;
      notifyListeners();
      onMessage?.call('Gagal merekam titik penuh. Pastikan botol terisi air.');
    }
  }

  Future<void> recordEmpty() async {
    busyEmpty = true;
    notifyListeners();
    final ok = await ble.tare();
    if (!ok) {
      busyEmpty = false;
      notifyListeners();
      onMessage?.call('Gagal mengirim perintah ke ESP32');
    }
  }

  Future<void> recordFull() async {
    busyFull = true;
    notifyListeners();
    final ok = await ble.calibrateFull();
    if (!ok) {
      busyFull = false;
      notifyListeners();
      onMessage?.call('Gagal mengirim perintah ke ESP32');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
