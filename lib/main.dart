import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Esp32LoadCellPage(),
  ));
}

class Esp32LoadCellPage extends StatefulWidget {
  const Esp32LoadCellPage({super.key});

  @override
  State<Esp32LoadCellPage> createState() => _Esp32LoadCellPageState();
}

class _Esp32LoadCellPageState extends State<Esp32LoadCellPage> {
  // Samakan persis dengan nama BLE dan UUID di kode ESP32 Load Cell
  final String targetDeviceName = "ESP32-LoadCell";
  final String serviceUuid = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  final String characteristicUuid = "beb5483e-36e1-4688-b7f5-ea07361b26a8";

  BluetoothDevice? connectedDevice;
  StreamSubscription<List<ScanResult>>? scanSubscription;
  StreamSubscription<List<int>>? valueSubscription;
  StreamSubscription<BluetoothConnectionState>? connectionSubscription;

  String statusText = "Siap memindai...";
  String rawWeightText = "0.00";
  double currentWeight = 0.0;
  bool isScanning = false;
  bool isUnitKg = false; // Toggle gram vs kilogram

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  // 1. Meminta izin Bluetooth & Lokasi (hanya di Android)
  Future<void> _requestPermissions() async {
    if (!kIsWeb && Platform.isAndroid) {
      await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();
    }
  }

  // 2. Memindai perangkat ESP32 Load Cell
  void _startScan() async {
    if (isScanning) return;

    setState(() {
      isScanning = true;
      statusText = "Mencari $targetDeviceName...";
    });

    // Mulai scan dengan timeout 10 detik
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));

    scanSubscription = FlutterBluePlus.scanResults.listen((results) async {
      for (ScanResult r in results) {
        final deviceName = r.device.platformName.isNotEmpty
            ? r.device.platformName
            : r.advertisementData.advName;

        // Mencocokkan nama "ESP32-LoadCell" atau yang mengandung "LoadCell"
        if (deviceName == targetDeviceName ||
            deviceName.contains("LoadCell") ||
            deviceName == "ESP32_BLE_Sender") {
          await FlutterBluePlus.stopScan();
          scanSubscription?.cancel();
          setState(() => isScanning = false);

          _connectToDevice(r.device);
          break;
        }
      }
    });

    Future.delayed(const Duration(seconds: 10), () {
      if (mounted && isScanning) {
        setState(() {
          isScanning = false;
          statusText = "Perangkat tidak ditemukan. Pastikan ESP32 aktif.";
        });
      }
    });
  }

  // 3. Menghubungkan ke ESP32 dan mendengarkan stream notifikasi berat
  Future<void> _connectToDevice(BluetoothDevice device) async {
    setState(() => statusText = "Menghubungkan ke ${device.platformName}...");

    try {
      // await device.connect(autoConnect: false);
      await device.connect(license: License.free, autoConnect: false);
      connectedDevice = device;
      final displayName = device.platformName.isNotEmpty
          ? device.platformName
          : targetDeviceName;
      setState(() => statusText = "Terhubung ke $displayName");

      // Dengarkan jika ESP32 terputus sewaktu-waktu
      connectionSubscription = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected && mounted) {
          setState(() {
            connectedDevice = null;
            statusText = "ESP32 terputus. Siap memindai ulang...";
          });
        }
      });

      // Temukan Service dan Characteristic Load Cell
      List<BluetoothService> services = await device.discoverServices();
      for (BluetoothService service in services) {
        if (service.uuid.toString().toLowerCase() ==
            serviceUuid.toLowerCase()) {
          for (BluetoothCharacteristic c in service.characteristics) {
            if (c.uuid.toString().toLowerCase() ==
                characteristicUuid.toLowerCase()) {
              // Aktifkan notifikasi BLE (Notify)
              await c.setNotifyValue(true);

              // Terima data berat setiap 1 detik dari ESP32
              valueSubscription = c.lastValueStream.listen((value) {
                if (value.isNotEmpty) {
                  final decoded = utf8.decode(value).trim();
                  final parsed = double.tryParse(decoded) ?? 0.0;
                  setState(() {
                    rawWeightText = decoded;
                    currentWeight = parsed;
                  });
                }
              });
            }
          }
        }
      }
    } catch (e) {
      setState(() => statusText = "Gagal terhubung: $e");
    }
  }

  // 4. Memutuskan koneksi
  Future<void> _disconnect() async {
    await connectionSubscription?.cancel();
    await valueSubscription?.cancel();
    await connectedDevice?.disconnect();
    setState(() {
      connectedDevice = null;
      statusText = "Terputus";
    });
  }

  @override
  void dispose() {
    scanSubscription?.cancel();
    connectionSubscription?.cancel();
    valueSubscription?.cancel();
    connectedDevice?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = connectedDevice != null;
    final displayWeight = isUnitKg
        ? (currentWeight / 1000.0).toStringAsFixed(3)
        : currentWeight.toStringAsFixed(2);
    final unitLabel = isUnitKg ? "kg" : "g";

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text(
          "Timbangan ESP32 Load Cell",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.blueGrey.shade800,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Kartu Status Koneksi
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isConnected
                      ? Colors.green.shade50
                      : (isScanning
                          ? Colors.amber.shade50
                          : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isConnected
                        ? Colors.green.shade300
                        : (isScanning
                            ? Colors.amber.shade300
                            : Colors.grey.shade300),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isConnected
                          ? Icons.bluetooth_connected
                          : (isScanning
                              ? Icons.bluetooth_searching
                              : Icons.bluetooth_disabled),
                      color: isConnected
                          ? Colors.green.shade700
                          : (isScanning
                              ? Colors.amber.shade800
                              : Colors.grey.shade600),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isConnected
                              ? Colors.green.shade900
                              : (isScanning
                                  ? Colors.amber.shade900
                                  : Colors.grey.shade800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Kartu Timbangan Digital (Weight Display)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x0F000000),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.scale_outlined,
                        size: 56,
                        color: isConnected
                            ? Colors.blueGrey.shade700
                            : Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "BERAT TERUKUR",
                        style: TextStyle(
                          fontSize: 13,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.blueGrey.shade400,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Tampilan Angka Digital Besar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            displayWeight,
                            style: TextStyle(
                              fontSize: 54,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: isConnected
                                  ? Colors.blueGrey.shade900
                                  : Colors.grey.shade400,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            unitLabel,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: isConnected
                                  ? Colors.blueGrey.shade600
                                  : Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Switch Unit Gram / Kilogram
                      ActionChip(
                        avatar: const Icon(Icons.swap_horiz, size: 18),
                        label: Text(
                          isUnitKg ? "Ganti ke Gram (g)" : "Ganti ke Kg",
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () {
                          setState(() {
                            isUnitKg = !isUnitKg;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Tombol Hubungkan / Putuskan
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: isScanning
                      ? null
                      : (isConnected ? _disconnect : _startScan),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isConnected
                        ? Colors.red.shade600
                        : Colors.blueGrey.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 1,
                  ),
                  icon: Icon(
                    isConnected
                        ? Icons.link_off
                        : (isScanning
                            ? Icons.hourglass_top
                            : Icons.bluetooth_searching),
                  ),
                  label: Text(
                    isConnected
                        ? "Putuskan Koneksi"
                        : (isScanning ? "Memindai..." : "Hubungkan ke Timbangan"),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}