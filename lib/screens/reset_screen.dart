import 'package:flutter/material.dart';

import '../services/ble_service.dart';
import '../services/hydration_controller.dart';

const _muted = Color(0xFF6B7A8C);
const _ink = Color(0xFF1F2A37);
const _border = Color(0xFFE3EAF3);
const _danger = Color(0xFFD92D20);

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
            style: FilledButton.styleFrom(backgroundColor: _danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  static String _calibrationMessage(CalibrationResetResult r) => switch (r) {
        CalibrationResetResult.ok =>
          'Kalibrasi direset. Lakukan Tare dan Kalibrasi ulang di menu Connect.',
        CalibrationResetResult.notConnected =>
          'Kalibrasi tidak direset: ESP32 belum terhubung.',
        CalibrationResetResult.unsupported =>
          'Kalibrasi tidak direset: firmware ESP32 belum mendukung perintah '
              'RESETCAL.',
        CalibrationResetResult.failed =>
          'Kalibrasi tidak direset: gagal mengirim perintah ke ESP32.',
      };

  Future<void> _clearHistory(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _confirm(
      context,
      title: 'Hapus history minum?',
      message: 'Semua ${controller.history.length} catatan minum akan '
          'dihapus permanen dan tidak bisa dikembalikan.',
      action: 'Hapus',
    );
    if (!ok) return;
    await controller.clearHistory();
    messenger.showSnackBar(
        const SnackBar(content: Text('History minum dihapus')));
  }

  Future<void> _resetSettings(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _confirm(
      context,
      title: 'Reset pengaturan?',
      message: 'Pengaturan pengingat kembali ke bawaan, dan HydroSense yang '
          'tersimpan dilupakan (koneksi otomatis dinyalakan lagi). '
          'History minum tidak berubah.',
      action: 'Reset',
    );
    if (!ok) return;
    await controller.resetReminderSettings();
    await ble.forgetSavedDevice();
    messenger.showSnackBar(
        const SnackBar(content: Text('Pengaturan dikembalikan ke bawaan')));
  }

  Future<void> _resetCalibration(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _confirm(
      context,
      title: 'Reset kalibrasi timbangan?',
      message: 'Kalibrasi dan tare di ESP32 dikembalikan ke default. '
          'Sebelum Tare dan Kalibrasi ulang, pembacaan berat tidak akurat.',
      action: 'Reset',
    );
    if (!ok) return;
    final result = await ble.resetCalibration();
    messenger
        .showSnackBar(SnackBar(content: Text(_calibrationMessage(result))));
  }

  Future<void> _resetAll(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final connected = ble.isConnected;
    final ok = await _confirm(
      context,
      title: 'Reset semua data?',
      message: 'Yang akan direset:\n'
          '• History minum\n'
          '• Pengaturan pengingat dan perangkat tersimpan\n'
          '• ${connected ? 'Kalibrasi timbangan di ESP32' : 'Kalibrasi timbangan: dilewati (ESP32 belum terhubung)'}'
          '\n\nTindakan ini tidak bisa dibatalkan.',
      action: 'Reset semua',
    );
    if (!ok) return;

    await controller.clearHistory();
    await controller.resetReminderSettings();
    await ble.forgetSavedDevice();
    final cal = connected
        ? await ble.resetCalibration()
        : CalibrationResetResult.notConnected;

    messenger.showSnackBar(SnackBar(
      content: Text(cal == CalibrationResetResult.ok
          ? 'Semua data direset. Lakukan Tare dan Kalibrasi ulang di menu Connect.'
          : 'History dan pengaturan direset. ${_calibrationMessage(cal)}'),
      duration: const Duration(seconds: 6),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Data'), centerTitle: true),
      body: ListenableBuilder(
        listenable: Listenable.merge([controller, ble]),
        builder: (context, _) {
          final connected = ble.isConnected;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const _SectionLabel('DATA APLIKASI'),
              _ResetTile(
                icon: Icons.history,
                title: 'Hapus history minum',
                subtitle: controller.history.isEmpty
                    ? 'Belum ada catatan'
                    : '${controller.history.length} catatan akan dihapus',
                enabled: controller.history.isNotEmpty,
                onTap: () => _clearHistory(context),
              ),
              _ResetTile(
                icon: Icons.notifications_off_outlined,
                title: 'Reset pengaturan',
                subtitle: 'Pengingat ke bawaan, lupakan perangkat tersimpan',
                onTap: () => _resetSettings(context),
              ),
              const SizedBox(height: 12),
              const _SectionLabel('PERANGKAT'),
              _ResetTile(
                icon: Icons.scale_outlined,
                title: 'Reset kalibrasi timbangan',
                subtitle: connected
                    ? 'Kembalikan kalibrasi ESP32 ke default'
                    : 'Hubungkan ke ESP32 terlebih dahulu',
                enabled: connected,
                onTap: () => _resetCalibration(context),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => _resetAll(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _danger,
                  side: const BorderSide(color: _danger),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Reset semua'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Reset semua menghapus history, mengembalikan pengaturan, dan '
                '(jika terhubung) mereset kalibrasi ESP32.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.1,
            color: _muted,
          ),
        ),
      );
}

class _ResetTile extends StatelessWidget {
  const _ResetTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            enabled: enabled,
            onTap: onTap,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: Color(0xFFFEECEB),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: _danger),
          ),
          title: Text(title,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
          subtitle: Text(subtitle,
              style: const TextStyle(fontSize: 13, color: _muted)),
            trailing: const Icon(Icons.chevron_right, color: _muted),
          ),
        ),
      ),
    );
  }
}
