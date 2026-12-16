import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'notification_service.dart';

/// Otak aplikasi: menerima data dari ESP32 (berat + record minum), menghitung
/// rata-rata per jam dan status, serta memicu notifikasi.
///
/// Deteksi minum dilakukan di firmware ESP32; aplikasi mencatat event MINUM.
class HydrationController extends ChangeNotifier {
  HydrationController(this._notifications);

  // --- Parameter ---
  static const bottleCapacityMl = 600.0;
  static const avgWindowHours = 3; // rata-rata dihitung dari 3 jam terakhir
  static const veryEnoughPerHour = 100.0;
  static const enoughPerHour = 70.0;
  static const _notifyCooldown = Duration(minutes: 15);
  static const _maxSeenKeys = 200;
  static const _historyDays = 90; // riwayat disimpan 90 hari
  static const dailyGoalMl = 2000.0; // ideal 2000 ml / 24 jam

  static const _historyKey = 'history';
  static const _settingsKey = 'reminder_settings';
  static const _seenKey = 'seen_events';
  static const _capacityKey = 'bottle_capacity_ml';

  final NotificationService _notifications;
  SharedPreferences? _prefs;
  Timer? _timer;

  List<DrinkEntry> history = [];
  ReminderSettings settings = const ReminderSettings();

  /// Berat air stabil terakhir (gram ~ ml) untuk tampilan level botol.
  double? weightGrams;

  /// Berat mentah terbaru (tidak menunggu stabil) untuk layar kalibrasi.
  double? liveWeightGrams;
  bool sensorError = false;
  bool isStable = false;
  bool isLifted = false;
  double capacityMl = bottleCapacityMl;

  /// Kunci event (bootId:seq) yang sudah dicatat, agar tidak dobel saat sinkron.
  final List<String> _seen = [];

  DrinkStatus? _lastStatus;
  DateTime? _lastNotified;

  /// Sisa air (ml) di botol, null bila belum ada data.
  double? get remainingMl => weightGrams?.clamp(0.0, capacityMl).toDouble();

  double get averagePerHour {
    final since = DateTime.now().subtract(const Duration(hours: avgWindowHours));
    final total = history
        .where((e) => e.time.isAfter(since))
        .fold<double>(0, (sum, e) => sum + e.ml);
    return total / avgWindowHours;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Total minum (ml) pada hari [day].
  double totalForDay(DateTime day) => history
      .where((e) => _sameDay(e.time, day))
      .fold<double>(0, (sum, e) => sum + e.ml);

  /// Jumlah catatan minum pada hari [day].
  int countForDay(DateTime day) =>
      history.where((e) => _sameDay(e.time, day)).length;

  /// Mengelompokkan riwayat minum per tanggal (hari terbaru di atas).
  Map<DateTime, List<DrinkEntry>> groupedHistory() {
    final groups = <DateTime, List<DrinkEntry>>{};
    for (final e in history.reversed) {
      final key = DateTime(e.time.year, e.time.month, e.time.day);
      groups.putIfAbsent(key, () => []).add(e);
    }
    return groups;
  }

  /// Total harian untuk [days] hari terakhir, dari yang terlama ke hari ini.
  List<DailyTotal> lastDays(int days) {
    final now = DateTime.now();
    return [
      for (var i = days - 1; i >= 0; i--)
        DailyTotal(
          day: DateTime(now.year, now.month, now.day - i),
          ml: totalForDay(DateTime(now.year, now.month, now.day - i)),
        ),
    ];
  }

  DrinkStatus get status {
    final avg = averagePerHour;
    if (avg > veryEnoughPerHour) return DrinkStatus.sangatCukupMinum;
    if (avg > enoughPerHour) return DrinkStatus.cukupMinum;
    return DrinkStatus.harusMinum;
  }

  Future<void> init() async {
    final prefs = _prefs = await SharedPreferences.getInstance();

    final cutoff = DateTime.now().subtract(const Duration(days: _historyDays));
    try {
      final raw = prefs.getString(_historyKey);
      if (raw != null) {
        history = (jsonDecode(raw) as List)
            .map((e) => DrinkEntry.fromJson(e as Map<String, dynamic>))
            .where((e) => e.time.isAfter(cutoff))
            .toList();
      }
      final s = prefs.getString(_settingsKey);
      if (s != null) {
        settings =
            ReminderSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);
      }
      _seen.addAll(prefs.getStringList(_seenKey) ?? const []);
      final cap = prefs.getDouble(_capacityKey);
      if (cap != null && cap > 0) capacityMl = cap;
    } catch (e) {
      debugPrint('Gagal memuat data tersimpan: $e');
    }

    _lastStatus = status;
    await _notifications.init();
    await _notifications.requestPermission(); // reminder + notifikasi koneksi
    await _reschedule();

    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
  }

  // ---------------------------------------------------------------- sensor

  void onReading(SensorReading r) {
    sensorError = r.sensorError;
    isStable = r.stable;
    isLifted = r.lifted || r.weightGrams < 0;

    if (!r.sensorError && !isLifted) {
      liveWeightGrams = r.weightGrams;
      // Hanya perbarui level air di Beranda saat pembacaan sudah stabil (atau belum ada nilai awal)
      // agar tidak ikut turun sesaat ketika botol baru mulai diangkat/diletakkan.
      if (r.stable || weightGrams == null) {
        weightGrams = r.weightGrams;
      }
    }
    notifyListeners();
  }

  Future<void> setBottleCapacity(double ml) async {
    if (ml <= 0) return;
    capacityMl = ml;
    await _prefs?.setDouble(_capacityKey, ml);
    notifyListeners();
  }

  /// Event minum dari ESP32.
  void onEvent(DeviceEvent e) {
    if (_seen.contains(e.key)) return;
    _seen.add(e.key);
    if (_seen.length > _maxSeenKeys) {
      _seen.removeRange(0, _seen.length - _maxSeenKeys);
    }
    _prefs?.setStringList(_seenKey, _seen);

    if (e.type == 'MINUM' && e.deltaMl < 0) {
      weightGrams = e.weightG < 0 ? 0.0 : e.weightG;
      _addDrink(DrinkEntry(e.time, (-e.deltaMl).toDouble()));
    }
  }

  void _addDrink(DrinkEntry entry) {
    history
      ..add(entry)
      ..sort((a, b) => a.time.compareTo(b.time));
    _persistHistory();
    _reschedule(); // pengingat berikutnya dihitung dari minum terakhir
    _evaluateStatus();
    notifyListeners();
  }

  // ---------------------------------------------------------- status/notif

  void _tick() {
    _evaluateStatus();
    notifyListeners();
  }

  /// Kirim notifikasi saat status BERUBAH menjadi "Harus minum".
  void _evaluateStatus() {
    final now = status;
    final prev = _lastStatus;
    _lastStatus = now;
    if (prev == null ||
        prev == DrinkStatus.harusMinum ||
        now != DrinkStatus.harusMinum) {
      return;
    }
    final t = DateTime.now();
    if (!settings.enabled || !settings.isActiveAt(t)) return;
    if (_lastNotified != null && t.difference(_lastNotified!) < _notifyCooldown) {
      return;
    }
    _lastNotified = t;
    _notifications.showNow(
      'Harus minum 💧',
      'Rata-rata minummu ${averagePerHour.round()} ml/jam. '
          'Saatnya minum air!',
    );
  }

  Future<void> _reschedule() => _notifications.scheduleReminders(
        settings,
        history.isEmpty ? DateTime.now() : history.last.time,
      );

  // ------------------------------------------------------------ pengaturan

  /// Mengembalikan false bila pengguna menolak izin notifikasi.
  Future<bool> updateSettings(ReminderSettings s) async {
    final turningOn = s.enabled && !settings.enabled;
    settings = s;
    await _prefs?.setString(_settingsKey, jsonEncode(s.toJson()));
    notifyListeners();
    var granted = true;
    if (turningOn) granted = await _notifications.requestPermission();
    await _reschedule();
    return granted;
  }

  /// Hapus semua catatan minum. Kunci event (_seen) sengaja dipertahankan
  /// agar record yang masih ada di buffer ESP32 tidak muncul lagi saat
  /// sinkronisasi berikutnya.
  Future<void> clearHistory() async {
    history = [];
    await _prefs?.remove(_historyKey);
    _lastStatus = status; // hindari notifikasi palsu akibat perubahan status
    await _reschedule();
    notifyListeners();
  }

  /// Kembalikan pengaturan pengingat ke bawaan.
  Future<void> resetReminderSettings() async {
    settings = const ReminderSettings();
    await _prefs?.remove(_settingsKey);
    await _reschedule();
    notifyListeners();
  }

  Future<void> _persistHistory() async {
    await _prefs?.setString(
      _historyKey,
      jsonEncode(history.map((e) => e.toJson()).toList()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
