import 'package:flutter/material.dart';

import '../models.dart';
import '../services/hydration_controller.dart';

const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const _muted = Color(0xFF6B7A8C);
const _ink = Color(0xFF1F2A37);
const _border = Color(0xFFE3EAF3);
const _blue = Color(0xFF2B79E0);

String _dayTitle(DateTime d) {
  final now = DateTime.now();
  final diff = DateTime(now.year, now.month, now.day)
      .difference(DateTime(d.year, d.month, d.day))
      .inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  return '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
}

String _fmtMl(double ml) => '${ml.round()} ml';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.controller});

  final HydrationController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History Minum'), centerTitle: true),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final today = DateTime.now();
          final todayTotal = controller.totalForDay(today);
          final todayCount = controller.history
              .where((e) =>
                  e.time.year == today.year &&
                  e.time.month == today.month &&
                  e.time.day == today.day)
              .length;

          // Kelompokkan per hari, hari terbaru di atas.
          final groups = <DateTime, List<DrinkEntry>>{};
          for (final e in controller.history.reversed) {
            final key = DateTime(e.time.year, e.time.month, e.time.day);
            groups.putIfAbsent(key, () => []).add(e);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _TodaySummary(total: todayTotal, count: todayCount),
              const SizedBox(height: 14),
              _WeekChart(days: controller.lastDays(7)),
              const SizedBox(height: 24),
              if (groups.isEmpty)
                const _EmptyState()
              else
                for (final entry in groups.entries) ...[
                  _DayHeader(
                    title: _dayTitle(entry.key),
                    total: entry.value.fold<double>(0, (s, e) => s + e.ml),
                  ),
                  _DayCard(entries: entry.value),
                  const SizedBox(height: 18),
                ],
            ],
          );
        },
      ),
    );
  }
}

BoxDecoration _cardDecoration([Color color = Colors.white]) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _border),
    );

class _TodaySummary extends StatelessWidget {
  const _TodaySummary({required this.total, required this.count});

  final double total;
  final int count;

  @override
  Widget build(BuildContext context) {
    const goal = HydrationController.dailyGoalMl;
    final progress = (total / goal).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(const Color(0xFFF4F8FE)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('HARI INI',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                  color: _muted)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('${total.round()}',
                    style: const TextStyle(
                        fontSize: 40,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: _ink)),
                const SizedBox(width: 6),
                Text('/ ${goal.round()} ml',
                    style: const TextStyle(fontSize: 15, color: _muted)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: const Color(0xFFDCE8F8),
              valueColor: const AlwaysStoppedAnimation(_blue),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$count kali minum · ${(progress * 100).round()}% dari target harian',
            style: const TextStyle(fontSize: 13, color: _muted),
          ),
        ],
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.days});

  final List<({DateTime day, double ml})> days;

  static const _chartHeight = 100.0;

  @override
  Widget build(BuildContext context) {
    const goal = HydrationController.dailyGoalMl;
    final maxDay = days.fold<double>(0, (m, d) => d.ml > m ? d.ml : m);
    final scaleMax = maxDay > goal ? maxDay : goal;
    final goalY = _chartHeight * (1 - goal / scaleMax);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('7 hari terakhir',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _ink)),
              ),
              const SizedBox(width: 8),
              Container(width: 14, height: 2, color: const Color(0xFFB8C4D3)),
              const SizedBox(width: 6),
              const Flexible(
                child: Text('Target 2000 ml',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: _muted)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: _chartHeight + 44,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 18 + goalY,
                  child: Container(height: 1, color: const Color(0xFFD5DEE9)),
                ),
                Row(
                  children: [
                    for (var i = 0; i < days.length; i++)
                      Expanded(
                        child: _Bar(
                          ml: days[i].ml,
                          height: _chartHeight * days[i].ml / scaleMax,
                          label: _days[days[i].day.weekday - 1],
                          isToday: i == days.length - 1,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.ml,
    required this.height,
    required this.label,
    required this.isToday,
  });

  final double ml;
  final double height;
  final String label;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          height: 18,
          child: Text(
            ml > 0 ? '${ml.round()}' : '',
            style: const TextStyle(fontSize: 10, color: _muted),
          ),
        ),
        SizedBox(
          height: _WeekChart._chartHeight,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              width: 20,
              height: ml > 0 ? height.clamp(4.0, _WeekChart._chartHeight) : 3,
              decoration: BoxDecoration(
                color: ml == 0
                    ? const Color(0xFFE3EAF3)
                    : isToday
                        ? _blue
                        : const Color(0xFFB9D6F7),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
            color: isToday ? _ink : _muted,
          ),
        ),
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.title, required this.total});

  final String title;
  final double total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
          ),
          Text('Total ${_fmtMl(total)}',
              style: const TextStyle(fontSize: 13, color: _muted)),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.entries});

  final List<DrinkEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 60, color: _border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8F2FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.water_drop_rounded,
                        size: 18, color: _blue),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      formatMinutes(entries[i].time.hour * 60 +
                          entries[i].time.minute),
                      style: const TextStyle(fontSize: 15, color: _ink),
                    ),
                  ),
                  Text('+${_fmtMl(entries[i].ml)}',
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _ink)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.water_drop_outlined, size: 48, color: Color(0xFFB8C4D3)),
          SizedBox(height: 12),
          Text('Belum ada catatan minum',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
          SizedBox(height: 4),
          Text(
            'Minum dari botol HydroSense dan catatannya akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _muted),
          ),
        ],
      ),
    );
  }
}
