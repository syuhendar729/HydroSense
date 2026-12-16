import 'package:flutter/material.dart';

import '../services/app_setup_service.dart';
import '../services/background_service.dart';
import '../services/ble_service.dart';
import '../services/calibration_service.dart';
import '../services/hydration_controller.dart';
import '../widgets/bottle_slide.dart';
import '../widgets/connect_slide.dart';
import 'home_screen.dart';

class StartingScreen extends StatefulWidget {
  const StartingScreen({
    super.key,
    required this.controller,
    required this.ble,
  });

  final HydrationController controller;
  final BleService ble;

  @override
  State<StartingScreen> createState() => _StartingScreenState();
}

class _StartingScreenState extends State<StartingScreen> {
  final _pageCtrl = PageController();
  late final CalibrationService _cal;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _cal = CalibrationService(
      ble: widget.ble,
      controller: widget.controller,
      onMessage: _snack,
      onEmptyDone: () {
        if (_page == 1) _goTo(2);
      },
    );
  }

  @override
  void dispose() {
    _cal.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _pageCtrl.animateToPage(
      page,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _finish() async {
    await AppSetupService().completeOnboarding();
    await BackgroundService.start(
      widget.ble.isConnected
          ? 'Terhubung ke ${widget.ble.connectedName ?? 'HydroSense'}'
          : 'Memantau hidrasi melalui Bluetooth...',
    );
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) =>
            HomeScreen(controller: widget.controller, ble: widget.ble),
      ),
    );
  }

  String? _emptyBadge(bool connected, double? liveMl) {
    if (_cal.emptyDone) return 'Berat botol: 0 g';
    if (!connected || liveMl == null) return null;
    return 'Berat botol: ${liveMl.round()} g';
  }

  String? _fullBadge(bool connected, double? liveMl, int capMl) {
    if (_cal.fullDone) {
      return 'Kapasitas botol: $capMl ml';
    }
    if (!connected || liveMl == null) return null;
    return 'Kapasitas botol: ${liveMl.round()} ml';
  }

  @override
  Widget build(BuildContext context) {
    final ble = widget.ble;
    final controller = widget.controller;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([ble, _cal, controller]),
          builder: (context, _) {
            final connected = ble.isConnected;
            final liveMl = controller.liveWeightGrams;
            final capMl = controller.capacityMl.round();

            return Column(
              children: [
                Expanded(
                  child: PageView(
                    controller: _pageCtrl,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [
                      ConnectSlide(ble: ble, onNext: () => _goTo(1)),
                      BottleSlide(
                        fraction: 0.0,
                        title: 'Botol Kosong',
                        subtitle:
                            'Letakkan botol dalam keadaan kosong di atas HydroSense.',
                        badgeText: _emptyBadge(connected, liveMl),
                        buttonLabel: _cal.busyEmpty
                            ? 'Merekam...'
                            : _cal.emptyDone
                            ? 'Rekam Ulang'
                            : 'Rekam Titik Kosong',
                        busy: _cal.busyEmpty,
                        done: _cal.emptyDone,
                        enabled: connected,
                        onAction: _cal.recordEmpty,
                        onSecondary: _cal.emptyDone ? () => _goTo(2) : null,
                        secondaryLabel: 'Lanjut',
                      ),
                      BottleSlide(
                        fraction: 1.0,
                        title: 'Botol Penuh',
                        subtitle:
                            'Isi botol hingga penuh lalu letakkan di atas HydroSense.',
                        badgeText: _fullBadge(connected, liveMl, capMl),
                        buttonLabel: _cal.busyFull
                            ? 'Merekam...'
                            : _cal.fullDone
                            ? 'Mulai Sekarang'
                            : 'Rekam Titik Penuh',
                        busy: _cal.busyFull,
                        done: _cal.fullDone,
                        enabled: connected || _cal.fullDone,
                        onAction: _cal.fullDone ? _finish : _cal.recordFull,
                        onSecondary: _cal.fullDone ? _cal.recordFull : null,
                        secondaryLabel: 'Rekam Ulang',
                      ),
                    ],
                  ),
                ),
                PageDots(count: 3, current: _page, onTap: _goTo),
              ],
            );
          },
        ),
      ),
    );
  }
}
