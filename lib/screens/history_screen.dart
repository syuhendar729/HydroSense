import 'package:flutter/material.dart';

import '../services/hydration_controller.dart';
import '../widgets/history_day_list.dart';
import '../widgets/today_summary.dart';
import '../widgets/week_chart.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _dayTitle(DateTime d) {
  final now = DateTime.now();
  final diff = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  return '${weekDays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.controller});

  final HydrationController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final today = DateTime.now();
          final todayTotal = controller.totalForDay(today);
          final todayCount = controller.countForDay(today);
          final groups = controller.groupedHistory();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              TodaySummary(total: todayTotal, count: todayCount),
              const SizedBox(height: 14),
              WeekChart(days: controller.lastDays(7)),
              const SizedBox(height: 24),
              if (groups.isEmpty)
                const HistoryEmptyState()
              else
                for (final entry in groups.entries) ...[
                  HistoryDayHeader(
                    title: _dayTitle(entry.key),
                    total: entry.value.fold<double>(0, (s, e) => s + e.ml),
                  ),
                  HistoryDayCard(entries: entry.value),
                  const SizedBox(height: 18),
                ],
            ],
          );
        },
      ),
    );
  }
}
