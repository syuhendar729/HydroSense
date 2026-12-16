import 'package:flutter/material.dart';

import '../services/app_setup_service.dart';
import '../services/ble_service.dart';
import '../services/hydration_controller.dart';
import '../theme.dart';
import 'log_screen.dart';
import 'starting_screen.dart';

class ResetScreen extends StatelessWidget {
  const ResetScreen({super.key, required this.controller, required this.ble});

  final HydrationController controller;
  final BleService ble;

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _clearHistory(BuildContext context) async {
    final ok = await _confirm(
      context,
      title: 'Hapus data minum?',
      message:
          'Semua ${controller.history.length} catatan minum akan '
          'dihapus permanen dan tidak bisa dikembalikan.',
      action: 'Hapus Data',
    );
    if (!ok) return;
    await controller.clearHistory();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Data minum berhasil dihapus')),
    );
  }

  Future<void> _resetAll(BuildContext context) async {
    final ok = await _confirm(
      context,
      title: 'Reset keseluruhan?',
      message:
          'Penting: Copot atau angkat botol dari alat terlebih dahulu agar '
          'alat dapat di-tare ke titik nol awal.\n\n'
          'Seluruh data riwayat minum, pengaturan, koneksi tersimpan, dan '
          'kalibrasi akan direset lalu kembali ke kalibrasi awal.',
      action: 'Reset Keseluruhan',
    );
    if (!ok) return;

    final calOk = await AppSetupService().resetAll(controller, ble);
    if (!context.mounted) return;
    if (!calOk) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kalibrasi ESP32 gagal direset.')),
      );
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => StartingScreen(controller: controller, ble: ble),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([controller, ble]),
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _ActionTile(
                icon: Icons.terminal,
                title: 'Log debug',
                subtitle: 'Lihat data raw BLE dari ESP32',
                iconColor: AppTheme.blue,
                iconBg: const Color(0xFFE8F2FF),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => LogScreen(ble: ble)),
                ),
              ),
              _ActionTile(
                icon: Icons.delete_outline,
                title: 'Hapus data',
                subtitle: controller.history.isEmpty
                    ? 'Belum ada catatan minum'
                    : 'Hapus ${controller.history.length} catatan minum',
                enabled: controller.history.isNotEmpty,
                onTap: () => _clearHistory(context),
              ),
              _ActionTile(
                icon: Icons.restart_alt,
                title: 'Reset keseluruhan',
                subtitle:
                    'Hapus semua data, reset kalibrasi, dan mulai dari awal',
                onTap: () => _resetAll(context),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
    this.iconColor = AppTheme.danger,
    this.iconBg = const Color(0xFFFEECEB),
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;
  final Color iconColor;
  final Color iconBg;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            enabled: enabled,
            onTap: onTap,
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            title: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
            subtitle: Text(
              subtitle,
              style: const TextStyle(fontSize: 13, color: AppTheme.muted),
            ),
            trailing: const Icon(Icons.chevron_right, color: AppTheme.muted),
          ),
        ),
      ),
    );
  }
}
