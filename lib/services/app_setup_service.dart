import 'package:shared_preferences/shared_preferences.dart';

import 'background_service.dart';
import 'ble_service.dart';
import 'hydration_controller.dart';

/// Mengelola status setup awal dan reset keseluruhan aplikasi.
class AppSetupService {
  static const _onboardingDoneKey = 'onboarding_done';

  Future<bool> isOnboarded() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingDoneKey) ?? false;
  }

  Future<void> completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingDoneKey, true);
  }

  /// Mereset seluruh data lokal dan kalibrasi ESP32 (jika terhubung).
  Future<bool> resetAll(HydrationController controller, BleService ble) async {
    await controller.clearHistory();
    await controller.resetReminderSettings();
    await controller.resetBottleState();
    await ble.forgetSavedDevice();
    await BackgroundService.stop();

    var calOk = true;
    if (ble.isConnected) {
      final result = await ble.resetCalibration();
      calOk = result == CalibrationResetResult.ok;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingDoneKey, false);
    return calOk;
  }
}
