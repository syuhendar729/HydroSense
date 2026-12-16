import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/models.dart';

/// Membungkus flutter_local_notifications: notifikasi langsung dan
/// pengingat terjadwal (tetap muncul walau aplikasi ditutup).
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const int _instantId = 9000;
  static const int _connectionId = 9001;
  static const int _maxScheduled = 40;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'hydro_reminder',
      'Pengingat minum',
      channelDescription: 'Pengingat untuk minum air',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  static const _connectionDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'hydro_connection',
      'Status koneksi',
      channelDescription: 'Pemberitahuan saat HydroSense tersambung atau terputus',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('Timezone gagal diatur, memakai UTC: $e');
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          macOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notifikasi tidak tersedia di platform ini: $e');
    }
  }

  /// Meminta izin notifikasi. Mengembalikan true jika diizinkan.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(
              alert: true, badge: true, sound: true) ??
          false;
    }
    final mac = _plugin.resolvePlatformSpecificImplementation<
        MacOSFlutterLocalNotificationsPlugin>();
    if (mac != null) {
      return await mac.requestPermissions(
              alert: true, badge: true, sound: true) ??
          false;
    }
    return false;
  }

  Future<void> showNow(String title, String body) async {
    if (!_ready) return;
    await _plugin.show(
      id: _instantId,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  /// Notifikasi koneksi. Memakai id tetap, jadi yang baru menggantikan yang lama.
  Future<void> showConnection(String title, String body) async {
    if (!_ready) return;
    await _plugin.show(
      id: _connectionId,
      title: title,
      body: body,
      notificationDetails: _connectionDetails,
    );
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
  }

  /// Menjadwalkan pengingat berkala: setiap [ReminderSettings.intervalMinutes]
  /// sejak [base] (minum terakhir), hanya di dalam jam aktif.
  Future<void> scheduleReminders(ReminderSettings s, DateTime base) async {
    if (!_ready) return;
    for (var i = 0; i < _maxScheduled; i++) {
      await _plugin.cancel(id: i);
    }
    if (!s.enabled) return;

    final interval = Duration(minutes: s.intervalMinutes);
    final earliest = DateTime.now().add(const Duration(minutes: 1));

    var t = base.add(interval);
    while (t.isBefore(earliest)) {
      t = t.add(interval);
    }

    for (var i = 0; i < _maxScheduled; i++) {
      t = s.nextActive(t);
      await _plugin.zonedSchedule(
        id: i,
        scheduledDate: tz.TZDateTime.from(t, tz.local),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Saatnya minum 💧',
        body: 'Sudah ${s.intervalMinutes} menit sejak minum terakhir. '
            'Yuk minum air!',
      );
      t = t.add(interval);
    }
  }
}
