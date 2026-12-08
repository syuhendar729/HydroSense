import 'package:flutter/material.dart';

import '../models.dart';
import '../services/hydration_controller.dart';

class ReminderScreen extends StatelessWidget {
  const ReminderScreen({super.key, required this.controller});

  final HydrationController controller;

  static const _intervals = [30, 45, 60, 90, 120];

  Future<void> _apply(BuildContext context, ReminderSettings s) async {
    final messenger = ScaffoldMessenger.of(context);
    final granted = await controller.updateSettings(s);
    if (!granted && s.enabled) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Izin notifikasi ditolak. Aktifkan lewat Pengaturan HP.'),
      ));
    }
  }

  Future<void> _pickTime(
      BuildContext context, int current, ValueChanged<int> onPicked) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null) onPicked(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reminder'), centerTitle: true),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final s = controller.settings;
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              SwitchListTile(
                title: const Text('Aktifkan pengingat'),
                subtitle: const Text('Notifikasi saat waktunya minum'),
                value: s.enabled,
                onChanged: (v) => _apply(context, s.copyWith(enabled: v)),
              ),
              const Divider(),
              ListTile(
                enabled: s.enabled,
                title: const Text('Ingatkan setiap'),
                subtitle: const Text('Dihitung sejak minum terakhir'),
                trailing: DropdownButton<int>(
                  value: _intervals.contains(s.intervalMinutes)
                      ? s.intervalMinutes
                      : 60,
                  onChanged: s.enabled
                      ? (v) => _apply(context, s.copyWith(intervalMinutes: v))
                      : null,
                  items: [
                    for (final m in _intervals)
                      DropdownMenuItem(
                        value: m,
                        child: Text(m < 60
                            ? '$m menit'
                            : m % 60 == 0
                                ? '${m ~/ 60} jam'
                                : '${m / 60} jam'),
                      ),
                  ],
                ),
              ),
              ListTile(
                enabled: s.enabled,
                title: const Text('Mulai dari jam'),
                trailing: Text(formatMinutes(s.startMinute),
                    style: const TextStyle(fontSize: 16)),
                onTap: s.enabled
                    ? () => _pickTime(context, s.startMinute,
                        (m) => _apply(context, s.copyWith(startMinute: m)))
                    : null,
              ),
              ListTile(
                enabled: s.enabled,
                title: const Text('Sampai jam'),
                trailing: Text(formatMinutes(s.endMinute),
                    style: const TextStyle(fontSize: 16)),
                onTap: s.enabled
                    ? () => _pickTime(context, s.endMinute,
                        (m) => _apply(context, s.copyWith(endMinute: m)))
                    : null,
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton.icon(
                  onPressed: controller.sendTestNotification,
                  icon: const Icon(Icons.notifications_outlined),
                  label: const Text('Tes notifikasi'),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Pengingat terjadwal tetap muncul walau aplikasi ditutup. '
                  'Selain itu, kamu juga mendapat notifikasi seketika saat '
                  'status berubah menjadi "Harus minum" (rata-rata < '
                  '70 ml/jam). Minum yang tercatat hanya terdeteksi saat '
                  'aplikasi terhubung ke ESP32.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
