import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/hydration_controller.dart';
import '../theme.dart';

const weekDays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// Grafik batang total minum 7 hari terakhir.
class WeekChart extends StatelessWidget {
  const WeekChart({super.key, required this.days});

  final List<DailyTotal> days;

  static const _chartHeight = 100.0;

  @override
  Widget build(BuildContext context) {
    const goal = HydrationController.dailyGoalMl;
    final maxDay = days.fold<double>(0, (m, d) => d.ml > m ? d.ml : m);
    final scaleMax = maxDay > goal ? maxDay : goal;
    final goalY = _chartHeight * (1 - goal / scaleMax);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: AppTheme.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '7 hari terakhir',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(width: 14, height: 2, color: const Color(0xFFB8C4D3)),
              const SizedBox(width: 6),
              const Flexible(
                child: Text(
                  'Target 2000 ml',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: AppTheme.muted),
                ),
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
                          label: weekDays[days[i].day.weekday - 1],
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
            style: const TextStyle(fontSize: 10, color: AppTheme.muted),
          ),
        ),
        SizedBox(
          height: WeekChart._chartHeight,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              width: 20,
              height: ml > 0 ? height.clamp(4.0, WeekChart._chartHeight) : 3,
              decoration: BoxDecoration(
                color: ml == 0
                    ? AppTheme.border
                    : isToday
                        ? AppTheme.blue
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
            color: isToday ? AppTheme.ink : AppTheme.muted,
          ),
        ),
      ],
    );
  }
}
