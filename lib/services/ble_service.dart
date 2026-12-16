import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pembacaan berkala dari ESP32 (characteristic Status, tiap 1 detik):
/// "W:123.4,S:1,L:0,E:0"
class SensorReading {
  const SensorReading(
    this.weightGrams, {
    this.stable = false,
    this.lifted = false,
    this.sensorError = false,
    this.battery,
  });

  /// Berat setelah tare (gram ~ ml air).
  final double weightGrams;
  final bool stable;

  /// Botol sedang diangkat dari timbangan.
  final bool lifted;
  final bool sensorError;

  /// Persen baterai 0-100 (opsional, dari Battery Service standar).
  final int? battery;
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
  final int timestamp; // epoch detik; < 1e9 berarti jam ESP32 belum sinkron
  final double weightG;
  final int deltaMl;
  final String type; // MINUM | ISI_ULANG | ANOMALI | PERLU_KONFIRMASI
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
    if (seq == null ||
        ts == null ||
        w == null ||
        delta == null ||
        boot == null) {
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

  /// Hanya untuk event terputus: apakah penyebabnya Bluetooth HP dimatikan.
  final bool bluetoothOff;
}

/// Koneksi BLE (GATT) ke firmware HydroSense di ESP32.
///
/// Service  7a9c0001-4e2b-4d8f-9a1c-5f3e8b2d1000 :
///   7a9c0002-... Status  (notify) -> "W:..,S:..,L:..,E:.."
///   7a9c0003-... Log     (notify) -> record event minum / isi ulang
///   7a9c0004-... Control (write)  -> "TARE", "CAL:500", "SYNC:[seq]", "TIME:[epoch]", "RESETCAL"
///
/// Koneksi berjalan otomatis: aplikasi memindai, menyambung ke perangkat
/// HydroSense, dan mengulang sendiri bila tidak ketemu atau terputus.
class BleService extends ChangeNotifier {
  BleService() {
    _adapterSub = FlutterBluePlus.adapterState.listen(_onAdapterState);
    _isScanningSub = FlutterBluePlus.isScanning.listen((scanning) {
      if (!scanning && status == BleStatus.scanning) {
        status = BleStatus.idle;
        message = _autoEnabled
            ? 'HydroSense belum ditemukan. Mencoba lagi...'
            : 'Perangkat tidak ditemukan. Pastikan ESP32 aktif.';
        _scheduleRetry();
        notifyListeners();
      }
    });
  }

  // Harus sama dengan firmware ESP32.
  static const targetDeviceName = 'HydroSense';
  static final serviceUuid = Guid('7a9c0001-4e2b-4d8f-9a1c-5f3e8b2d1000');
  static final statusUuid = Guid('7a9c0002-4e2b-4d8f-9a1c-5f3e8b2d1000');
  static final logUuid = Guid('7a9c0003-4e2b-4d8f-9a1c-5f3e8b2d1000');
  static final controlUuid = Guid('7a9c0004-4e2b-4d8f-9a1c-5f3e8b2d1000');
  static final batteryServiceUuid = Guid('180F');
  static final batteryLevelUuid = Guid('2A19');

  static const _savedDeviceKey = 'ble_saved_device';
  static const _autoKey = 'ble_auto_connect';
  static const _retryDelay = Duration(seconds: 20);
  static const _btOffMessage =
      'Bluetooth HP mati. Nyalakan Bluetooth untuk menyambung.';

  BleStatus status = BleStatus.idle;
  String message = 'Belum terhubung';

  /// Info terakhir dari ESP32 (hasil tare/kalibrasi, error sensor).
  String? notice;
  List<ScanResult> results = [];
  String? connectedName;
  BluetoothAdapterState adapter = BluetoothAdapterState.unknown;

  /// Log mentah (raw) komunikasi BLE dengan ESP32 untuk debugging.
  static const _maxRawLogs = 120;
  final List<String> rawLogs = [];

  final _readings = StreamController<SensorReading>.broadcast();
  final _events = StreamController<DeviceEvent>.broadcast();
  final _connection = StreamController<BleConnectionEvent>.broadcast();
  Stream<SensorReading> get readings => _readings.stream;
  Stream<DeviceEvent> get events => _events.stream;

  /// Event tersambung / terputus, dipakai untuk menampilkan notifikasi.
  Stream<BleConnectionEvent> get connectionEvents => _connection.stream;

  BluetoothDevice? _device;
  BluetoothCharacteristic? _control;
  String? _savedId;
  bool _autoEnabled = true;
  bool _initialized = false;
  int? _lastBattery;
  Completer<bool>? _resetCalWaiter;
  Timer? _retryTimer;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<bool>? _isScanningSub;
  StreamSubscription<BluetoothAdapterState>? _adapterSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _statusSub;
  StreamSubscription<List<int>>? _logSub;
  StreamSubscription<List<int>>? _batterySub;

  bool get isConnected => status == BleStatus.connected;

  bool get isBluetoothOff =>
      adapter == BluetoothAdapterState.off ||
      adapter == BluetoothAdapterState.turningOff;

  BluetoothIssue get bluetoothIssue {
    if (isBluetoothOff) return BluetoothIssue.off;
    if (adapter == BluetoothAdapterState.unauthorized) {
      return BluetoothIssue.unauthorized;
    }
    if (adapter == BluetoothAdapterState.unavailable) {
      return BluetoothIssue.unavailable;
    }
    return BluetoothIssue.none;
  }

  /// Android bisa menyalakan Bluetooth lewat dialog sistem; iOS tidak.
  bool get canTurnOnBluetooth => !kIsWeb && Platform.isAndroid;

  Future<void> turnOnBluetooth() async {
    try {
      await FlutterBluePlus.turnOn();
    } catch (e) {
      notice = 'Tidak bisa menyalakan Bluetooth: $e';
      notifyListeners();
    }
  }

  void _onAdapterState(BluetoothAdapterState s) {
    final was = adapter;
    adapter = s;

    if (isBluetoothOff) {
      _retryTimer?.cancel();
      if (status == BleStatus.connected) {
        _onUnexpectedDisconnect();
      } else {
        status = BleStatus.idle;
      }
      message = _btOffMessage;
    } else if (s == BluetoothAdapterState.on &&
        was != BluetoothAdapterState.on) {
      // Bluetooth baru dinyalakan: sambung otomatis.
      if (_initialized && _autoEnabled && status == BleStatus.idle) {
        startScan(fromAuto: true);
      }
    }
    notifyListeners();
  }

  static String nameOf(ScanResult r) => r.device.platformName.isNotEmpty
      ? r.device.platformName
      : r.advertisementData.advName;

  static bool isTarget(ScanResult r) =>
      nameOf(r).contains(targetDeviceName) ||
      r.advertisementData.serviceUuids.contains(serviceUuid);

  /// Dipanggil saat aplikasi mulai: minta izin lalu sambung otomatis.
  Future<void> init() async {
    await _ensurePermissions();
    final prefs = await SharedPreferences.getInstance();
    _savedId = prefs.getString(_savedDeviceKey);
    _autoEnabled = prefs.getBool(_autoKey) ?? true;
    _initialized = true;
    if (_autoEnabled) {
      if (_savedId != null && _savedId!.isNotEmpty && !isBluetoothOff) {
        // Sambung langsung ke perangkat tersimpan tanpa perlu scan ulang.
        await connect(BluetoothDevice.fromId(_savedId!));
      } else {
        await startScan(fromAuto: true);
      }
    }
  }

  Future<void> _ensurePermissions() async {
    if (!kIsWeb && Platform.isAndroid) {
      await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();
    }
  }

  Future<void> _setAuto(bool value) async {
    _autoEnabled = value;
    if (!value) _retryTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoKey, value);
  }

  void _scheduleRetry([Duration? delay]) {
    _retryTimer?.cancel();
    if (!_autoEnabled) return;
    _retryTimer = Timer(delay ?? _retryDelay, () {
      if (_autoEnabled && status == BleStatus.idle) {
        startScan(fromAuto: true);
      }
    });
  }

  /// Memindai perangkat. Jika [fromAuto] false (dipicu pengguna), koneksi
  /// otomatis diaktifkan kembali.
  Future<void> startScan({bool fromAuto = false}) async {
    if (status == BleStatus.scanning || status == BleStatus.connecting) return;
    if (isConnected) return;
    if (!fromAuto) await _setAuto(true);
    await _ensurePermissions();

    if (isBluetoothOff) {
      // Tidak perlu mencoba ulang berkala; sambung otomatis saat Bluetooth menyala.
      status = BleStatus.idle;
      message = _btOffMessage;
      notifyListeners();
      return;
    }

    results = [];
    status = BleStatus.scanning;
    message = 'Memindai perangkat...';
    notifyListeners();

    await _scanSub?.cancel();
    _scanSub = FlutterBluePlus.scanResults.listen((list) {
      results = list.where((r) => nameOf(r).isNotEmpty).toList()
        ..sort((a, b) {
          if (isTarget(a) != isTarget(b)) return isTarget(a) ? -1 : 1;
          return b.rssi.compareTo(a.rssi);
        });

      if (_autoEnabled && status == BleStatus.scanning) {
        for (final r in list) {
          if (isTarget(r) || r.device.remoteId.str == _savedId) {
            connect(r.device);
            return;
          }
        }
      }
      notifyListeners();
    });

    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
    } catch (e) {
      status = BleStatus.idle;
      message = 'Gagal memindai: $e';
      _scheduleRetry();
      notifyListeners();
    }
  }

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
  }

  Future<void> connect(BluetoothDevice device) async {
    if (status == BleStatus.connecting || isConnected) return;
    final name = device.platformName.isNotEmpty
        ? device.platformName
        : targetDeviceName;
    status = BleStatus.connecting;
    message = 'Menghubungkan ke $name...';
    notifyListeners();

    await FlutterBluePlus.stopScan();
    await _scanSub?.cancel();

    try {
      await device.connect(license: License.nonprofit, autoConnect: false);
      _device = device;

      await _connSub?.cancel();
      _connSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _onUnexpectedDisconnect();
        }
      });

      if (!kIsWeb && Platform.isAndroid) {
        try {
          await device.clearGattCache();
        } catch (_) {}
      }

      BluetoothCharacteristic? statusChar, logChar, controlChar;
      final services = await device.discoverServices();
      for (final s in services) {
        for (final c in s.characteristics) {
          if (s.uuid == serviceUuid) {
            if (c.uuid == statusUuid) statusChar = c;
            if (c.uuid == logUuid) logChar = c;
            if (c.uuid == controlUuid) controlChar = c;
          } else if (s.uuid == batteryServiceUuid &&
              c.uuid == batteryLevelUuid) {
            await _setupBatteryChar(c);
          }
        }
      }

      // Fallback auto-sync UUID: jika UUID firmware berbeda, deteksi service
      // kustom yang punya characteristic notify + write secara otomatis.
      final extraNotifyChars = <BluetoothCharacteristic>[];
      if (statusChar == null) {
        for (final s in services) {
          final u = s.uuid.str.toLowerCase();
          if (u == '1800' ||
              u == '1801' ||
              u == '180f' ||
              u.startsWith('00001800') ||
              u.startsWith('00001801') ||
              u.startsWith('0000180f')) {
            continue;
          }
          final notifies = s.characteristics
              .where((c) => c.properties.notify || c.properties.indicate)
              .toList();
          final writes = s.characteristics
              .where(
                (c) => c.properties.write || c.properties.writeWithoutResponse,
              )
              .toList();
          if (notifies.isNotEmpty && writes.isNotEmpty) {
            statusChar = notifies.first;
            if (notifies.length > 1) logChar = notifies[1];
            if (notifies.length > 2) extraNotifyChars.addAll(notifies.skip(2));
            controlChar = writes.first;
            _addRawLog('BLE_SYNC', 'Auto-sync UUID service: ${s.uuid}');
            break;
          }
        }
      }

      if (statusChar == null) {
        final found = services.map((s) => s.uuid.str).join(', ');
        _addRawLog(
          'BLE_ERR',
          'Service $serviceUuid tidak ditemukan. Terbaca: [$found]',
        );
        await _teardown();
        status = BleStatus.idle;
        message =
            'Service HydroSense tidak ditemukan. '
            'Cek UUID di firmware ESP32.';
        notifyListeners();
        return;
      }

      await statusChar.setNotifyValue(true);
      await _statusSub?.cancel();
      _statusSub = statusChar.onValueReceived.listen(_onAutoPacket);

      if (logChar != null) {
        await logChar.setNotifyValue(true);
        await _logSub?.cancel();
        _logSub = logChar.onValueReceived.listen(_onAutoPacket);
      }
      for (final extra in extraNotifyChars) {
        await extra.setNotifyValue(true);
        extra.onValueReceived.listen(_onAutoPacket);
      }
      _control = controlChar;

      final prefs = await SharedPreferences.getInstance();
      _savedId = device.remoteId.str;
      await prefs.setString(_savedDeviceKey, _savedId!);

      connectedName = name;
      status = BleStatus.connected;
      message = 'Terhubung ke $name';
      notifyListeners();
      _connection.add(BleConnectionEvent.connected(name));

      await _syncWithDevice();
    } catch (e) {
      await _teardown();
      status = BleStatus.idle;
      message = 'Gagal terhubung: $e';
      _scheduleRetry();
      notifyListeners();
    }
  }

  /// Sinkronkan jam ESP32, lalu minta semua record yang tersimpan di
  /// buffernya (minum saat aplikasi tidak terhubung). Duplikat dibuang
  /// oleh HydrationController berdasarkan bootId:seq.
  Future<void> _syncWithDevice() async {
    final epoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await sendCommand('TIME:$epoch');
    await sendCommand('SYNC:0');
  }

  Future<void> _setupBatteryChar(BluetoothCharacteristic c) async {
    try {
      final v = await c.read();
      if (v.isNotEmpty) _lastBattery = v.first.clamp(0, 100);
      await c.setNotifyValue(true);
      await _batterySub?.cancel();
      _batterySub = c.onValueReceived.listen((v) {
        if (v.isNotEmpty) _lastBattery = v.first.clamp(0, 100);
      });
    } catch (e) {
      debugPrint('Battery service tidak bisa dibaca: $e');
    }
  }

  void _addRawLog(String channel, String text) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    rawLogs.add('[$hh:$mm:$ss] $channel: $text');
    if (rawLogs.length > _maxRawLogs) {
      rawLogs.removeRange(0, rawLogs.length - _maxRawLogs);
    }
    notifyListeners();
  }

  void clearRawLogs() {
    rawLogs.clear();
    notifyListeners();
  }

  /// Routing otomatis paket notify dari ESP32 berdasarkan format payload,
  /// sehingga tetap sinkron walau UUID characteristic berbeda urutan.
  void _onAutoPacket(List<int> value) {
    if (value.isEmpty) return;
    final text = utf8.decode(value, allowMalformed: true).trim();
    if (DeviceEvent.parse(text) != null) {
      _onLogData(value);
    } else {
      _onStatusData(value);
    }
  }

  void _onStatusData(List<int> value) {
    if (value.isEmpty) return;
    final text = utf8.decode(value, allowMalformed: true).trim();
    _addRawLog('STATUS', text);

    if (text.startsWith('W:')) {
      final fields = <String, String>{};
      for (final part in text.split(',')) {
        final i = part.indexOf(':');
        if (i > 0) fields[part.substring(0, i)] = part.substring(i + 1);
      }
      final w = double.tryParse(fields['W'] ?? '');
      if (w == null || w.isNaN) return;
      _readings.add(
        SensorReading(
          w,
          stable: fields['S'] == '1',
          lifted: fields['L'] == '1',
          sensorError: fields['E'] == '1',
          battery: _lastBattery,
        ),
      );
      return;
    }

    if (text == 'RESETCAL_OK') _resetCalWaiter?.complete(true);

    final info = switch (text) {
      'RESETCAL_OK' => 'Kalibrasi dikembalikan ke default',
      'TARE_OK' => 'Tare berhasil',
      'TARE_FAIL' => 'Tare gagal: sensor timbangan tidak merespons',
      'CAL_OK' => 'Kalibrasi berhasil',
      'CAL_FAIL' => 'Kalibrasi gagal: beban referensi tidak terbaca',
      'SENSOR_ERROR' => 'Sensor timbangan (HX711) tidak merespons',
      _ => null,
    };
    if (info != null) {
      notice = info;
      notifyListeners();
    }
  }

  void _onLogData(List<int> value) {
    if (value.isEmpty) return;
    final raw = utf8.decode(value, allowMalformed: true).trim();
    _addRawLog('LOG', raw);
    final event = DeviceEvent.parse(raw);
    if (event != null) _events.add(event);
  }

  /// Kirim perintah ke characteristic Control. False bila gagal.
  Future<bool> sendCommand(String command) async {
    final c = _control;
    if (c == null || !isConnected) return false;
    try {
      await c.write(utf8.encode(command));
      _addRawLog('TX', command);
      return true;
    } catch (e) {
      _addRawLog('TX_ERR', '$command ($e)');
      notice = 'Gagal mengirim perintah: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> tare() => sendCommand('TARE');

  /// Mengembalikan kalibrasi di ESP32 ke default. Firmware harus mendukung
  /// perintah RESETCAL; bila tidak ada balasan dalam 4 detik, dianggap
  /// belum didukung.
  Future<CalibrationResetResult> resetCalibration() async {
    if (!isConnected) return CalibrationResetResult.notConnected;
    final waiter = _resetCalWaiter = Completer<bool>();
    if (!await sendCommand('RESETCAL')) {
      _resetCalWaiter = null;
      return CalibrationResetResult.failed;
    }
    final ok = await waiter.future.timeout(
      const Duration(seconds: 4),
      onTimeout: () => false,
    );
    _resetCalWaiter = null;
    return ok ? CalibrationResetResult.ok : CalibrationResetResult.unsupported;
  }

  /// Lupakan perangkat tersimpan dan nyalakan lagi koneksi otomatis
  /// (kembali ke kondisi awal). Koneksi yang sedang aktif tidak diputus.
  Future<void> forgetSavedDevice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_savedDeviceKey);
    _savedId = null;
    await _setAuto(true);
    notifyListeners();
    if (status == BleStatus.idle) await startScan(fromAuto: true);
  }

  Future<bool> calibrate(double knownGrams) =>
      sendCommand('CAL:${knownGrams.toStringAsFixed(1)}');

  void _onUnexpectedDisconnect() {
    if (status != BleStatus.connected) return;
    _teardown();
    status = BleStatus.idle;
    message = isBluetoothOff
        ? _btOffMessage
        : 'ESP32 terputus. Mencoba menyambung ulang...';
    notifyListeners();
    _scheduleRetry(const Duration(seconds: 3));
    // Tunda sebentar agar status adapter (mis. Bluetooth dimatikan) sudah
    // terbaca sebelum penyebab terputusnya ditentukan.
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!_connection.isClosed) {
        _connection.add(BleConnectionEvent.lost(bluetoothOff: isBluetoothOff));
      }
    });
  }

  /// Putus atas permintaan pengguna: koneksi otomatis dimatikan sampai
  /// pengguna menekan "Cari perangkat" lagi.
  Future<void> disconnect() async {
    await _setAuto(false);
    await _teardown();
    status = BleStatus.idle;
    message = 'Terputus';
    notifyListeners();
  }

  Future<void> _teardown() async {
    await _connSub?.cancel();
    await _statusSub?.cancel();
    await _logSub?.cancel();
    await _batterySub?.cancel();
    _connSub = _statusSub = _logSub = _batterySub = null;
    _control = null;
    final d = _device;
    _device = null;
    connectedName = null;
    try {
      await d?.disconnect();
    } catch (_) {}
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _scanSub?.cancel();
    _isScanningSub?.cancel();
    _adapterSub?.cancel();
    _teardown();
    _readings.close();
    _events.close();
    _connection.close();
    super.dispose();
  }
}
