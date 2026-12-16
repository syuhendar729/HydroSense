import 'package:flutter/material.dart';

import '../services/ble_service.dart';
import '../services/hydration_controller.dart';
import '../theme.dart';
import '../widgets/banners.dart';
import '../widgets/bottle_view.dart';
import '../widgets/daily_progress_card.dart';
import '../widgets/level_meter.dart';
import '../widgets/scan_sheet.dart';

/// Konten utama tab Beranda: botol air, meteran, dan target harian.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.controller, required this.ble});

  final HydrationController controller;
  final BleService ble;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HydroSense'),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        actions: [
          ListenableBuilder(
            listenable: ble,
            builder: (_, _) => IconButton(
              tooltip: ble.isConnected ? 'Terhubung' : 'Cari HydroSense',
              onPressed: () => showBleScanSheet(context, ble),
              icon: Icon(
                ble.isConnected
                    ? Icons.bluetooth_connected
                    : Icons.bluetooth_searching,
                color: ble.isConnected
                    ? const Color(0xFF16A34A)
                    : AppTheme.muted,
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([controller, ble]),
        builder: (context, _) {
          final remaining = controller.remainingMl;
          final capacity = controller.capacityMl;
          final fraction = (remaining ?? 0) / capacity;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                if (ble.bluetoothIssue != BluetoothIssue.none)
                  BluetoothBanner(ble: ble)
                else if (!ble.isConnected)
                  InfoBanner(
                    icon: Icons.bluetooth_searching,
                    tone: BannerTone.info,
                    title: ble.message,
                    actionLabel: 'Cari',
                    onAction: () => showBleScanSheet(context, ble),
                  ),
                if (ble.isConnected && controller.sensorError)
                  const InfoBanner(
                    icon: Icons.error_outline,
                    tone: BannerTone.error,
                    title: 'Sensor alat tidak merespons',
                    subtitle: 'Cek kabel HX711 pada ESP32.',
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, constraints) => Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: constraints.maxWidth,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _BottleSection(
                                fraction: fraction,
                                capacity: capacity,
                                remaining: remaining,
                              ),
                              const SizedBox(height: 16),
                              if (ble.isConnected && controller.isLifted)
                                const _LiftedBadge(),
                              DailyProgressCard(
                                todayMl: controller.totalForDay(DateTime.now()),
                                goalMl: HydrationController.dailyGoalMl,
                                lastDrink: controller.history.isEmpty
                                    ? null
                                    : controller.history.last,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BottleSection extends StatelessWidget {
  const _BottleSection({
    required this.fraction,
    required this.capacity,
    required this.remaining,
  });

  final double fraction;
  final double capacity;
  final double? remaining;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: BottleView.bodyHeight + BottleView.shadowExtra,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 250,
            height: 250,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0xFFE8F2FF), Color(0x00E8F2FF)],
              ),
            ),
          ),
          Row(
            children: [
              const Expanded(child: SizedBox()),
              BottleView(fraction: fraction),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: LevelMeter(
                      fraction: fraction,
                      maxMl: capacity,
                      remainingMl: remaining,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LiftedBadge extends StatelessWidget {
  const _LiftedBadge();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8E6),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: const Color(0xFFF5A524).withValues(alpha: 0.4),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.pan_tool_alt_outlined, size: 14, color: Color(0xFF7A4B00)),
            SizedBox(width: 6),
            Text(
              'Botol sedang diangkat',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF7A4B00),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
