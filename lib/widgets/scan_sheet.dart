import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/ble_service.dart';
import '../theme.dart';

/// Menampilkan bottom sheet untuk memindai dan menyambung perangkat BLE.
void showBleScanSheet(BuildContext context, BleService ble) {
  if (!ble.isConnected && ble.bluetoothIssue == BluetoothIssue.none) {
    ble.startScan();
  }
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => ListenableBuilder(
      listenable: ble,
      builder: (_, _) {
        final busy = ble.status == BleStatus.scanning ||
            ble.status == BleStatus.connecting;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Perangkat HydroSense',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy || ble.isConnected ? null : ble.startScan,
                    child: Text(busy ? 'Mencari...' : 'Pindai Ulang'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                ble.message,
                style: const TextStyle(fontSize: 13, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              if (ble.results.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Belum ada perangkat ditemukan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted),
                  ),
                )
              else
                for (final ScanResult r in ble.results)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      BleService.isTarget(r)
                          ? Icons.water_drop
                          : Icons.bluetooth,
                      color: BleService.isTarget(r)
                          ? AppTheme.blue
                          : AppTheme.muted,
                    ),
                    title: Text(BleService.nameOf(r)),
                    subtitle: Text('Sinyal ${r.rssi} dBm'),
                    onTap: busy
                        ? null
                        : () {
                            ble.connect(r.device);
                            Navigator.pop(ctx);
                          },
                  ),
            ],
          ),
        );
      },
    ),
  );
}
