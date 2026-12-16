/// Pembacaan berkala dari ESP32 (characteristic Status):
/// "W:123.4,S:1,L:0,E:0"
class SensorReading {
  const SensorReading(
    this.weightGrams, {
    this.stable = false,
    this.lifted = false,
    this.sensorError = false,
  });

  final double weightGrams;
  final bool stable;
  final bool lifted;
  final bool sensorError;
}

/// Record event dari ESP32 (characteristic Log):
/// "seq,ts,berat,delta_ml,TIPE,bootId"
class DeviceEvent {
  const DeviceEvent({
    required this.seq,
    required this.timestamp,
    required this.weightG,
    required this.deltaMl,
    required this.type,
    required this.bootId,
  });

  final int seq;
  final int timestamp;
  final double weightG;
  final int deltaMl;
  final String type;
  final int bootId;

  /// Kunci unik, karena seq di ESP32 mulai dari 1 setiap boot.
  String get key => '$bootId:$seq';

  DateTime get time => timestamp >= 1000000000
      ? DateTime.fromMillisecondsSinceEpoch(timestamp * 1000)
      : DateTime.now();

  static DeviceEvent? parse(String text) {
    final p = text.trim().split(',');
    if (p.length < 6) return null;
    final seq = int.tryParse(p[0]);
    final ts = int.tryParse(p[1]);
    final w = double.tryParse(p[2]);
    final delta = int.tryParse(p[3]);
    final boot = int.tryParse(p[5]);
    if (seq == null || ts == null || w == null || delta == null || boot == null) {
      return null;
    }
    return DeviceEvent(
      seq: seq,
      timestamp: ts,
      weightG: w,
      deltaMl: delta,
      type: p[4].trim(),
      bootId: boot,
    );
  }
}

enum BleStatus { idle, scanning, connecting, connected }

/// Hasil permintaan reset kalibrasi ke ESP32.
enum CalibrationResetResult { ok, notConnected, unsupported, failed }

/// Masalah pada Bluetooth HP yang perlu ditangani pengguna.
enum BluetoothIssue { none, off, unauthorized, unavailable }

/// Perubahan koneksi ke HydroSense (untuk notifikasi).
class BleConnectionEvent {
  const BleConnectionEvent.connected(this.deviceName)
      : connected = true,
        bluetoothOff = false;

  const BleConnectionEvent.lost({required this.bluetoothOff})
      : connected = false,
        deviceName = null;

  final bool connected;
  final String? deviceName;
  final bool bluetoothOff;
}
