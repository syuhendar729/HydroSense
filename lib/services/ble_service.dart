import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ble_models.dart';

export '../models/ble_models.dart';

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

  static const _savedDeviceKey = 'ble_saved_device';
  static const _autoKey = 'ble_auto_connect';
  static const _calOffsetKey = 'ble_cal_offset';
  static const _calScaleKey = 'ble_cal_scale';
  static const _retryDelay = Duration(seconds: 5);
  static const _btOffMessage =
      'Bluetooth HP mati. Nyalakan Bluetooth untuk menyambung.';

  BleStatus status = BleStatus.idle;
  String message = 'Belum terhubung';

  /// Info terakhir dari ESP32 (hasil tare/kalibrasi, error sensor).
  String? notice;
  List<ScanResult> results = [];
  String? connectedName;
  BluetoothAdapterState adapter = BluetoothAdapterState.unknown;

  final _readings = StreamController<SensorReading>.broadcast();
  final _events = StreamController<DeviceEvent>.broadcast();
  final _connection = StreamController<BleConnectionEvent>.broadcast();
  final _statusMessages = StreamController<String>.broadcast();
  Stream<SensorReading> get readings => _readings.stream;
  Stream<DeviceEvent> get events => _events.stream;

  /// Event tersambung / terputus, dipakai untuk menampilkan notifikasi.
  Stream<BleConnectionEvent> get connectionEvents => _connection.stream;

  /// Pesan status non-berat dari ESP32 (TARE_OK, CAL_OK, RESETCAL_OK, dll).
  Stream<String> get statusMessages => _statusMessages.stream;

  static const _maxDebugLogs = 150;
  final List<String> debugLogs = [];

  BluetoothDevice? _device;
  BluetoothCharacteristic? _control;
  String? _savedId;
  int? _calOffset;
  double? _calScale;
  bool _autoEnabled = true;
  bool _initialized = false;
  Completer<bool>? _resetCalWaiter;
  Timer? _retryTimer;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<bool>? _isScanningSub;
  StreamSubscription<BluetoothAdapterState>? _adapterSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _statusSub;
  StreamSubscription<List<int>>? _logSub;
  final List<StreamSubscription<List<int>>> _extraSubs = [];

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
    _calOffset = prefs.getInt(_calOffsetKey);
    _calScale = prefs.getDouble(_calScaleKey);
    _autoEnabled = prefs.getBool(_autoKey) ?? true;
    _initialized = true;
    if (_autoEnabled) {
      if (_savedId != null && _savedId!.isNotEmpty && !isBluetoothOff) {
        // Coba sambung langsung ke perangkat tersimpan; bila gagal, pindai ulang.
        await connect(BluetoothDevice.fromId(_savedId!));
        if (!isConnected && _autoEnabled && status == BleStatus.idle) {
          await startScan(fromAuto: true);
        }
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
      await device.connect(
        license: License.nonprofit,
        autoConnect: false,
        timeout: const Duration(seconds: 6),
      );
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
            break;
          }
        }
      }

      if (statusChar == null) {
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
        _extraSubs.add(extra.onValueReceived.listen(_onAutoPacket));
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

  /// Sinkronkan jam ESP32, pulihkan kalibrasi tersimpan bila ada,
  /// lalu minta record minum dan status berat air terkini.
  Future<void> _syncWithDevice() async {
    final prefs = await SharedPreferences.getInstance();
    final savedOffset = _calOffset ?? prefs.getInt(_calOffsetKey);
    final savedScale = _calScale ?? prefs.getDouble(_calScaleKey);
    if (savedOffset != null && savedScale != null) {
      final ok = await sendCommand(
        'SETCAL:$savedOffset,${savedScale.toStringAsFixed(2)}',
      );
      if (!ok) return;
    }
    final epoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (!await sendCommand('TIME:$epoch')) return;
    if (!await sendCommand('SYNC:0')) return;
    await sendCommand('STATUS');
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

  void _addDebugLog(String tag, String text) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    debugLogs.add('[$hh:$mm:$ss] $tag: $text');
    if (debugLogs.length > _maxDebugLogs) {
      debugLogs.removeRange(0, debugLogs.length - _maxDebugLogs);
    }
    notifyListeners();
  }

  void clearDebugLogs() {
    debugLogs.clear();
    notifyListeners();
  }

  void _onStatusData(List<int> value) {
    if (value.isEmpty) return;
    final text = utf8.decode(value, allowMalformed: true).trim();
    _addDebugLog('STATUS', text);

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
        ),
      );
      return;
    }

    if (text.startsWith('CAL_DATA:')) {
      final parts = text.substring(9).split(',');
      if (parts.length == 2) {
        final offset = int.tryParse(parts[0].trim());
        final scale = double.tryParse(parts[1].trim());
        if (offset != null && scale != null) {
          _calOffset = offset;
          _calScale = scale;
          SharedPreferences.getInstance().then((prefs) {
            prefs.setInt(_calOffsetKey, offset);
            prefs.setDouble(_calScaleKey, scale);
          });
        }
      }
      return;
    }

    if (text == 'RESETCAL_OK') {
      _calOffset = null;
      _calScale = null;
      SharedPreferences.getInstance().then((prefs) {
        prefs.remove(_calOffsetKey);
        prefs.remove(_calScaleKey);
      });
      _resetCalWaiter?.complete(true);
    }
    if (!_statusMessages.isClosed) _statusMessages.add(text);

    final info = switch (text) {
      'RESETCAL_OK' => 'Kalibrasi dikembalikan ke default',
      'TARE_OK' => 'Tare berhasil',
      'TARE_FAIL' => 'Tare gagal: sensor alat tidak merespons',
      'CAL_FAIL' => 'Kalibrasi gagal: botol penuh belum terbaca',
      _ => text.startsWith('CAL_OK') ? 'Kalibrasi berhasil' : null,
    };
    if (info != null) {
      notice = info;
      notifyListeners();
    }
  }

  void _onLogData(List<int> value) {
    if (value.isEmpty) return;
    final raw = utf8.decode(value, allowMalformed: true).trim();
    _addDebugLog('LOG', raw);
    final event = DeviceEvent.parse(raw);
    if (event != null) _events.add(event);
  }

  /// Kirim perintah ke characteristic Control. False bila gagal.
  Future<bool> sendCommand(String command) async {
    final c = _control;
    if (c == null || !isConnected) return false;
    try {
      await c.write(utf8.encode(command));
      _addDebugLog('TX', command);
      return true;
    } catch (e) {
      _addDebugLog('TX_ERR', '$command ($e)');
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
    await prefs.remove(_calOffsetKey);
    await prefs.remove(_calScaleKey);
    _savedId = null;
    _calOffset = null;
    _calScale = null;
    await _setAuto(true);
    notifyListeners();
    if (status == BleStatus.idle) await startScan(fromAuto: true);
  }

  Future<bool> calibrateFull() => sendCommand('CAL');

  Future<void> _onUnexpectedDisconnect() async {
    if (status != BleStatus.connected && status != BleStatus.connecting) return;
    final wasConnected = status == BleStatus.connected;
    await _teardown();
    status = BleStatus.idle;
    message = isBluetoothOff
        ? _btOffMessage
        : 'ESP32 terputus. Mencoba menyambung ulang...';
    notifyListeners();
    _scheduleRetry(const Duration(seconds: 3));
    if (!wasConnected) return;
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
    for (final s in _extraSubs) {
      await s.cancel();
    }
    _extraSubs.clear();
    _connSub = _statusSub = _logSub = null;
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
    _statusMessages.close();
    super.dispose();
  }
}
