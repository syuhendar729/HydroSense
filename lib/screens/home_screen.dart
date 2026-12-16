import 'package:flutter/material.dart';

import '../services/ble_service.dart';
import '../services/hydration_controller.dart';
import '../theme.dart';
import '../widgets/home_tab.dart';
import 'history_screen.dart';
import 'reminder_screen.dart';
import 'setting_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller, required this.ble});

  final HydrationController controller;
  final BleService ble;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          HomeTab(controller: widget.controller, ble: widget.ble),
          HistoryScreen(controller: widget.controller),
          ReminderScreen(controller: widget.controller),
          SettingScreen(controller: widget.controller, ble: widget.ble),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0xFFE8F2FF),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.water_drop_outlined),
            selectedIcon: Icon(Icons.water_drop, color: AppTheme.blue),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            selectedIcon: Icon(Icons.history, color: AppTheme.blue),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications, color: AppTheme.blue),
            label: 'Pengingat',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings, color: AppTheme.blue),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}
