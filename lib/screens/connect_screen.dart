import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/ble_service.dart';
import '../services/hydration_controller.dart';
import '../widgets/banners.dart';
import '../widgets/raw_log_panel.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key, required this.controller, required this.ble});

  final HydrationController controller;
  final BleService ble;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _calField = TextEditingController(text: '500');

  @override
  void dispose() {
    _calField.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function() action, String sent) async {
    final messenger = ScaffoldMessenger.of(context);
    FocusScope.of(context).unfocus();
    final ok = await action();
    messenger.showSnackBar(SnackBar(
      content: Text(ok ? sent : 'Gagal mengirim perintah ke ESP32'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final ble = widget.ble;
    final controller = widget.controller;

    return Scaffold(
      appBar: AppBar(title: const Text('Connect'), centerTitle: true),
      body: ListenableBuilder(
        listenable: Listenable.merge([ble, controller]),
        builder: (context, _) {
          final busy = ble.status == BleStatus.scanning ||
              ble.status == BleStatus.connecting;
          final connected = ble.isConnected;
          final btIssue = ble.bluetoothIssue != BluetoothIssue.none;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              BluetoothBanner(ble: ble),
              Card(
                elevation: 0,
                color: connected
                    ? const Color(0xFFE8F5E9)
                    : const Color(0xFFF5F5F5),
                child: ListTile(
                  leading: Icon(
                    connected
                        ? Icons.bluetooth_connected
                        : busy
                            ? Icons.bluetooth_searching
                            : Icons.bluetooth_disabled,
                  ),
                  title: Text(ble.message),
                  subtitle: Text([
                    if (controller.weightGrams != null)
                      'Berat terbaca: '
                          '${controller.weightGrams!.toStringAsFixed(1)} g',
                    if (ble.notice != null) ble.notice!,
                  ].join('\n')),
                  isThreeLine: controller.weightGrams != null &&
                      ble.notice != null,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Koneksi berjalan otomatis: aplikasi mencari "HydroSense" '
                'dan menyambung sendiri, termasuk saat terputus.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 12),
              if (connected)
                FilledButton.tonalIcon(
                  onPressed: ble.disconnect,
                  icon: const Icon(Icons.link_off),
                  label: const Text('Putuskan (matikan koneksi otomatis)'),
                )
              else
                FilledButton.icon(
                  onPressed: busy || btIssue ? null : ble.startScan,
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.search),
                  label: Text(busy ? 'Memproses...' : 'Cari perangkat'),
                ),
              if (!connected && ble.results.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Text('Perangkat ditemukan',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                for (final ScanResult r in ble.results)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(BleService.isTarget(r)
                        ? Icons.water_drop
                        : Icons.bluetooth),
                    title: Text(BleService.nameOf(r)),
                    subtitle: Text('Sinyal ${r.rssi} dBm'),
                    trailing: BleService.isTarget(r)
                        ? const Chip(label: Text('HydroSense'))
                        : null,
                    onTap: busy ? null : () => ble.connect(r.device),
                  ),
              ],
              const SizedBox(height: 28),
              const Text('Kalibrasi timbangan',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text(
                '1. Letakkan botol KOSONG di atas load cell, lalu tekan Tare.\n'
                '2. Letakkan beban referensi (mis. 500 g), isi beratnya, lalu '
                'tekan Kalibrasi.\n'
                'Hasilnya disimpan permanen di ESP32.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: connected
                    ? () => _run(ble.tare, 'Perintah Tare dikirim...')
                    : null,
                icon: const Icon(Icons.exposure_zero),
                label: const Text('Tare (botol kosong)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _calField,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Beban referensi (g)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: connected
                        ? () {
                            final g = double.tryParse(
                                _calField.text.replaceAll(',', '.'));
                            if (g == null || g <= 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Masukkan berat > 0')));
                              return;
                            }
                            _run(() => ble.calibrate(g),
                                'Perintah kalibrasi dikirim...');
                          }
                        : null,
                    child: const Text('Kalibrasi'),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              RawBleLogPanel(ble: ble),
            ],
          );
        },
      ),
    );
  }
}
