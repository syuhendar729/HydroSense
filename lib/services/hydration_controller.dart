import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'drink_database_service.dart';
import 'notification_service.dart';

/// Mengelola data hidrasi, status minum, dan pemicu notifikasi.
class HydrationController extends ChangeNotifier {
  HydrationController(this._notifications, [DrinkDatabaseService? db])
    : _db = db ?? DrinkDatabaseService();

  static const bottleCapacityMl = 600.0;
  static const avgWindowHours = 3;
  static const veryEnoughPerHour = 100.0;
  static const enoughPerHour = 70.0;
  static const dailyGoalMl = 2000.0;
  static const _notifyCooldown = Duration(minutes: 15);
  static const _maxSeenKeys = 200;
  static const _historyDays = 90;

  static const _settingsKey = 'reminder_settings';
  static const _seenKey = 'seen_events';
  static const _capacityKey = 'bottle_capacity_ml';
  static const _lastWeightKey = 'last_weight_grams';

  final NotificationService _notifications;
  final DrinkDatabaseService _db;
  SharedPreferences? _prefs;
  Timer? _timer;

  List<DrinkEntry> history = [];
  ReminderSettings settings = const ReminderSettings();

  double? weightGrams;
  double? liveWeightGrams;
  bool sensorError = false;
  bool isStable = false;
  bool isLifted = false;
  double capacityMl = bottleCapacityMl;

  final List<String> _seen = [];
  DrinkStatus? _lastStatus;
  DateTime? _lastNotified;

  /// Sisa air (ml) di botol, null bila belum ada data.
  double? get remainingMl => weightGrams?.clamp(0.0, capacityMl).toDouble();

  /// Rata-rata konsumsi air per jam dalam 3 jam terakhir.
  double get averagePerHour {
    final since = DateTime.now().subtract(
      const Duration(hours: avgWindowHours),
    );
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

  /// Total harian untuk [days] hari terakhir, dari terlama ke hari ini.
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
      history = await _db.getRecentHistory(cutoff);

      final s = prefs.getString(_settingsKey);
      if (s != null) {
        settings = ReminderSettings.fromJson(
          jsonDecode(s) as Map<String, dynamic>,
        );
      }
      _seen.addAll(prefs.getStringList(_seenKey) ?? const []);

      final cap = prefs.getDouble(_capacityKey);
      if (cap != null && cap > 0) capacityMl = cap;

      final lastW = prefs.getDouble(_lastWeightKey);
      if (lastW != null && lastW >= 0) weightGrams = lastW;
    } catch (e) {
      debugPrint('Gagal memuat data tersimpan: $e');
    }

    _lastStatus = status;
    await _notifications.init();
    await _notifications.requestPermission();
    await _reschedule();

    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
  }

  /// Memperbarui pembacaan sensor dari ESP32; level botol hanya diubah saat stabil.
  void onReading(SensorReading r) {
    sensorError = r.sensorError;
    isStable = r.stable;
    isLifted = r.lifted || r.weightGrams < 0;

    if (!r.sensorError && !isLifted) {
      liveWeightGrams = r.weightGrams;
      if (r.stable || weightGrams == null) {
        weightGrams = r.weightGrams;
        _prefs?.setDouble(_lastWeightKey, r.weightGrams);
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

  /// Mencatat event MINUM dari ESP32 dan membuang duplikat via bootId:seq.
  void onEvent(DeviceEvent e) {
    if (_seen.contains(e.key)) return;
    _seen.add(e.key);
    if (_seen.length > _maxSeenKeys) {
      _seen.removeRange(0, _seen.length - _maxSeenKeys);
    }
    _prefs?.setStringList(_seenKey, _seen);

    if (e.type == 'MINUM' && e.deltaMl < 0) {
      final w = e.weightG < 0 ? 0.0 : e.weightG;
      weightGrams = w;
      _prefs?.setDouble(_lastWeightKey, w);
      _addDrink(DrinkEntry(e.time, (-e.deltaMl).toDouble()));
    }
  }

  void _addDrink(DrinkEntry entry) {
    history
      ..add(entry)
      ..sort((a, b) => a.time.compareTo(b.time));
    _db.insert(entry);
    _reschedule();
    _evaluateStatus();
    notifyListeners();
  }

  void _tick() {
    _evaluateStatus();
    notifyListeners();
  }

  /// Mengirim notifikasi seketika saat status berubah menjadi "Harus minum".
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
    if (_lastNotified != null &&
        t.difference(_lastNotified!) < _notifyCooldown) {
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

  /// Menyimpan pengaturan pengingat; mengembalikan false jika izin ditolak.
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

  /// Menghapus seluruh catatan minum (kunci _seen dipertahankan agar tidak duplikat).
  Future<void> clearHistory() async {
    history = [];
    await _db.clearAll();
    _lastStatus = status;
    await _reschedule();
    notifyListeners();
  }

  /// Mengembalikan pengaturan pengingat ke bawaan.
  Future<void> resetReminderSettings() async {
    settings = const ReminderSettings();
    await _prefs?.remove(_settingsKey);
    await _reschedule();
    notifyListeners();
  }

  /// Menghapus kapasitas dan berat terakhir botol saat reset keseluruhan.
  Future<void> resetBottleState() async {
    capacityMl = bottleCapacityMl;
    weightGrams = null;
    liveWeightGrams = null;
    await _prefs?.remove(_capacityKey);
    await _prefs?.remove(_lastWeightKey);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _db.close();
    super.dispose();
  }
}
