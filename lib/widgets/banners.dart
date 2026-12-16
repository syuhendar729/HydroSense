import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/ble_service.dart';

enum BannerTone { info, warning, error }

/// Banner informasi dengan gaya yang sama di semua layar.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = BannerTone.info,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final BannerTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (bg, accent, fg) = switch (tone) {
      BannerTone.info => (
        const Color(0xFFEEF4FF),
        const Color(0xFF3B82F6),
        const Color(0xFF1E3A8A),
      ),
      BannerTone.warning => (
        const Color(0xFFFFF8E6),
        const Color(0xFFF5A524),
        const Color(0xFF7A4B00),
      ),
      BannerTone.error => (
        const Color(0xFFFFF1F0),
        const Color(0xFFE5484D),
        const Color(0xFF8E1B1F),
      ),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: fg.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: fg),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Instruksi saat Bluetooth HP mati / izin belum diberikan. Tidak tampil
/// bila tidak ada masalah.
class BluetoothBanner extends StatelessWidget {
  const BluetoothBanner({super.key, required this.ble});

  final BleService ble;

  @override
  Widget build(BuildContext context) {
    switch (ble.bluetoothIssue) {
      case BluetoothIssue.none:
        return const SizedBox.shrink();
      case BluetoothIssue.off:
        final canTurnOn = ble.canTurnOnBluetooth;
        return InfoBanner(
          icon: Icons.bluetooth_disabled,
          tone: BannerTone.warning,
          title: 'Bluetooth HP belum menyala',
          subtitle: canTurnOn
              ? 'Nyalakan Bluetooth agar aplikasi bisa terhubung ke botol '
                    'HydroSense. Koneksi akan tersambung otomatis.'
              : 'Buka Pengaturan > Bluetooth (atau Control Center) lalu '
                    'aktifkan. Koneksi akan tersambung otomatis.',
          actionLabel: canTurnOn ? 'Nyalakan' : null,
          onAction: ble.turnOnBluetooth,
        );
      case BluetoothIssue.unauthorized:
        return InfoBanner(
          icon: Icons.lock_outline,
          tone: BannerTone.warning,
          title: 'Izin Bluetooth dibutuhkan',
          subtitle: 'Izinkan HydroSense memakai Bluetooth di Pengaturan HP.',
          actionLabel: 'Pengaturan',
          onAction: openAppSettings,
        );
      case BluetoothIssue.unavailable:
        return const InfoBanner(
          icon: Icons.bluetooth_disabled,
          tone: BannerTone.error,
          title: 'Perangkat tidak mendukung Bluetooth',
          subtitle: 'HydroSense membutuhkan Bluetooth Low Energy.',
        );
    }
  }
}
