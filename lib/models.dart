/// Status hidrasi berdasarkan rata-rata minum per jam.
///  - Sangat cukup minum : > 100 ml/jam
///  - Cukup minum        : > 70 ml/jam
///  - Harus minum        : <= 70 ml/jam
enum DrinkStatus {
  harusMinum('Harus minum'),
  cukupMinum('Cukup minum'),
  sangatCukupMinum('Sangat cukup minum');

  const DrinkStatus(this.label);
  final String label;
}

/// Satu catatan minum (hasil deteksi penurunan berat botol).
class DrinkEntry {
  const DrinkEntry(this.time, this.ml);

  final DateTime time;
  final double ml;

  Map<String, dynamic> toJson() => {
        't': time.millisecondsSinceEpoch,
        'ml': ml,
      };

  factory DrinkEntry.fromJson(Map<String, dynamic> json) => DrinkEntry(
        DateTime.fromMillisecondsSinceEpoch(json['t'] as int),
        (json['ml'] as num).toDouble(),
      );
}

/// Pengaturan pengingat minum.
class ReminderSettings {
  const ReminderSettings({
    this.enabled = true,
    this.intervalMinutes = 60,
    this.startMinute = 7 * 60,
    this.endMinute = 22 * 60,
  });

  final bool enabled;

  /// Jarak antar pengingat (menit), dihitung sejak minum terakhir.
  final int intervalMinutes;

  /// Jam aktif pengingat, dalam menit sejak 00:00.
  final int startMinute;
  final int endMinute;

  ReminderSettings copyWith({
    bool? enabled,
    int? intervalMinutes,
    int? startMinute,
    int? endMinute,
  }) =>
      ReminderSettings(
        enabled: enabled ?? this.enabled,
        intervalMinutes: intervalMinutes ?? this.intervalMinutes,
        startMinute: startMinute ?? this.startMinute,
        endMinute: endMinute ?? this.endMinute,
      );

  /// Apakah [t] berada di dalam jam aktif (mendukung rentang lewat tengah malam).
  bool isActiveAt(DateTime t) {
    final m = t.hour * 60 + t.minute;
    if (startMinute == endMinute) return true;
    return startMinute < endMinute
        ? (m >= startMinute && m < endMinute)
        : (m >= startMinute || m < endMinute);
  }

  /// Waktu terdekat >= [t] yang berada di jam aktif.
  DateTime nextActive(DateTime t) {
    if (isActiveAt(t)) return t;
    var start = DateTime(t.year, t.month, t.day)
        .add(Duration(minutes: startMinute));
    if (!start.isAfter(t)) {
      start = DateTime(t.year, t.month, t.day + 1)
          .add(Duration(minutes: startMinute));
    }
    return start;
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'interval': intervalMinutes,
        'start': startMinute,
        'end': endMinute,
      };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    const d = ReminderSettings();
    return ReminderSettings(
      enabled: json['enabled'] as bool? ?? d.enabled,
      intervalMinutes: json['interval'] as int? ?? d.intervalMinutes,
      startMinute: json['start'] as int? ?? d.startMinute,
      endMinute: json['end'] as int? ?? d.endMinute,
    );
  }
}

String formatMinutes(int minuteOfDay) {
  final h = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
  final m = (minuteOfDay % 60).toString().padLeft(2, '0');
  return '$h.$m';
}
