import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/hydration_controller.dart';
import '../theme.dart';

class ReminderScreen extends StatelessWidget {
  const ReminderScreen({super.key, required this.controller});

  final HydrationController controller;

  static const _intervals = [30, 45, 60, 90, 120];

  Future<void> _apply(BuildContext context, ReminderSettings s) async {
    final granted = await controller.updateSettings(s);
    if (!context.mounted) return;
    if (!granted && s.enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Izin notifikasi ditolak. Aktifkan lewat Pengaturan HP.',
          ),
        ),
      );
    }
  }

  Future<void> _pickTime(
    BuildContext context,
    int current,
    ValueChanged<int> onPicked,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null) onPicked(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengingat'),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final s = controller.settings;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Material(
                color: s.enabled
                    ? AppTheme.surfaceSoft
                    : const Color(0xFFF8FAFC),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppTheme.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  activeThumbColor: AppTheme.blue,
                  title: const Text(
                    'Aktifkan pengingat',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  subtitle: const Text(
                    'Notifikasi saat waktunya minum',
                    style: TextStyle(fontSize: 13, color: AppTheme.muted),
                  ),
                  value: s.enabled,
                  onChanged: (v) => _apply(context, s.copyWith(enabled: v)),
                ),
              ),
              const SizedBox(height: 16),
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 4, 4, 8),
                child: Text(
                  'JADWAL PENGINGAT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                    color: AppTheme.muted,
                  ),
                ),
              ),
              Opacity(
                opacity: s.enabled ? 1 : 0.5,
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: AppTheme.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        enabled: s.enabled,
                        leading: const Icon(
                          Icons.timer_outlined,
                          color: AppTheme.blue,
                        ),
                        title: const Text(
                          'Ingatkan setiap',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                        subtitle: const Text(
                          'Sejak minum terakhir',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.muted,
                          ),
                        ),
                        trailing: DropdownButton<int>(
                          underline: const SizedBox(),
                          value: _intervals.contains(s.intervalMinutes)
                              ? s.intervalMinutes
                              : 60,
                          onChanged: s.enabled
                              ? (v) => _apply(
                                  context,
                                  s.copyWith(intervalMinutes: v),
                                )
                              : null,
                          items: [
                            for (final m in _intervals)
                              DropdownMenuItem(
                                value: m,
                                child: Text(
                                  m < 60 ? '$m menit' : '${m ~/ 60} jam',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.ink,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: AppTheme.border),
                      _TimeTile(
                        icon: Icons.wb_sunny_outlined,
                        title: 'Mulai dari jam',
                        minute: s.startMinute,
                        enabled: s.enabled,
                        onTap: () => _pickTime(
                          context,
                          s.startMinute,
                          (m) => _apply(context, s.copyWith(startMinute: m)),
                        ),
                      ),
                      const Divider(height: 1, color: AppTheme.border),
                      _TimeTile(
                        icon: Icons.nights_stay_outlined,
                        title: 'Sampai jam',
                        minute: s.endMinute,
                        enabled: s.enabled,
                        onTap: () => _pickTime(
                          context,
                          s.endMinute,
                          (m) => _apply(context, s.copyWith(endMinute: m)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pengingat terjadwal tetap muncul walau aplikasi ditutup. '
                'Kamu juga mendapat notifikasi seketika saat rata-rata minum '
                'kurang dari 70 ml/jam.',
                style: TextStyle(
                  color: AppTheme.muted,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.icon,
    required this.title,
    required this.minute,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final int minute;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: enabled,
      leading: Icon(icon, color: AppTheme.blue),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.ink,
        ),
      ),
      trailing: Text(
        formatMinutes(minute),
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppTheme.blue,
        ),
      ),
      onTap: enabled ? onTap : null,
    );
  }
}
