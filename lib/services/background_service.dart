import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Mengelola Android Foreground Service agar BLE tetap aktif di latar belakang.
abstract final class BackgroundService {
  static const _channel = MethodChannel('com.learning.hydrosense/foreground');

  static Future<void> start([String? status]) => _invoke('start', status);

  static Future<void> update(String status) => _invoke('update', status);

  static Future<void> stop() => _invoke('stop');

  static Future<void> _invoke(String method, [String? status]) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        method,
        status == null ? null : {'status': status},
      );
    } catch (e) {
      debugPrint('Foreground service $method gagal: $e');
    }
  }
}
