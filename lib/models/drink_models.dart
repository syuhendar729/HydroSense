/// Status hidrasi berdasarkan rata-rata minum per jam (jendela 3 jam).
enum DrinkStatus {
  harusMinum,
  cukupMinum,
  sangatCukupMinum,
}

/// Satu catatan minum hasil deteksi penurunan berat botol.
class DrinkEntry {
  const DrinkEntry(this.time, this.ml);

  final DateTime time;
  final double ml;
}

/// Ringkasan total konsumsi air dalam satu hari.
class DailyTotal {
  const DailyTotal({required this.day, required this.ml});

  final DateTime day;
  final double ml;
}
