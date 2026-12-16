/// Status hidrasi berdasarkan rata-rata minum per jam.
/// - Sangat cukup minum : > 100 ml/jam
/// - Cukup minum        : > 70 ml/jam
/// - Harus minum        : <= 70 ml/jam
enum DrinkStatus {
  harusMinum('Harus minum'),
  cukupMinum('Cukup minum'),
  sangatCukupMinum('Sangat cukup minum');

  const DrinkStatus(this.label);
  final String label;
}

/// Satu catatan minum hasil deteksi penurunan berat botol.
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

/// Ringkasan total konsumsi air dalam satu hari.
class DailyTotal {
  const DailyTotal({required this.day, required this.ml});

  final DateTime day;
  final double ml;
}
