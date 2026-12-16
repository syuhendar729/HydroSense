import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/ble_service.dart';
import '../theme.dart';
import 'banners.dart';

/// Slide pertama: pengecekan Bluetooth dan koneksi ke ESP32 HydroSense.
class ConnectSlide extends StatelessWidget {
  const ConnectSlide({super.key, required this.ble, required this.onNext});

  final BleService ble;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final connected = ble.isConnected;
    final busy = ble.status == BleStatus.scanning ||
        ble.status == BleStatus.connecting;
    final btIssue = ble.bluetoothIssue != BluetoothIssue.none;

    return CenteredSlide(
      children: [
        BluetoothBanner(ble: ble),
        Container(
          width: 132,
          height: 132,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color(0xFFE8F2FF), Color(0x00E8F2FF)],
            ),
          ),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: connected
                    ? const Color(0xFFE8F5E9)
                    : const Color(0xFFE8F2FF),
              ),
              child: Icon(
                connected
                    ? Icons.bluetooth_connected
                    : Icons.bluetooth_searching,
                size: 36,
                color: connected ? const Color(0xFF16A34A) : AppTheme.blue,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          connected ? 'HydroSense Terhubung' : 'Hubungkan Botol',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppTheme.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          connected ? 'Perangkat siap untuk dikalibrasi.' : ble.message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, color: AppTheme.muted),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: connected
              ? FilledButton(
                  onPressed: onNext,
                  style: slideButtonStyle(),
                  child: const Text('Lanjut'),
                )
              : FilledButton.icon(
                  onPressed: busy || btIssue ? null : ble.startScan,
                  style: slideButtonStyle(),
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.search),
                  label: Text(busy ? 'Mencari...' : 'Cari Perangkat'),
                ),
        ),
        if (!connected && ble.results.isNotEmpty) ...[
          const SizedBox(height: 16),
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppTheme.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final ScanResult r in ble.results)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      BleService.isTarget(r)
                          ? Icons.water_drop
                          : Icons.bluetooth,
                      color:
                          BleService.isTarget(r) ? AppTheme.blue : AppTheme.muted,
                    ),
                    title: Text(BleService.nameOf(r)),
                    subtitle: Text('${r.rssi} dBm'),
                    onTap: busy ? null : () => ble.connect(r.device),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

ButtonStyle slideButtonStyle() => FilledButton.styleFrom(
      backgroundColor: AppTheme.blue,
      padding: const EdgeInsets.symmetric(vertical: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );

class PageDots extends StatelessWidget {
  const PageDots({
    super.key,
    required this.count,
    required this.current,
    required this.onTap,
  });

  final int count;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            GestureDetector(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: current == i ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: current == i ? AppTheme.blue : const Color(0xFFD5E3F5),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CenteredSlide extends StatelessWidget {
  const CenteredSlide({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 40),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}
