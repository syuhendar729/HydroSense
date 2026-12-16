import 'package:flutter/material.dart';

import '../services/hydration_controller.dart';
import '../theme.dart';

/// Ringkasan total minum hari ini terhadap target harian.
class TodaySummary extends StatelessWidget {
  const TodaySummary({super.key, required this.total, required this.count});

  final double total;
  final int count;

  @override
  Widget build(BuildContext context) {
    const goal = HydrationController.dailyGoalMl;
    final progress = (total / goal).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.card(AppTheme.surfaceSoft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'HARI INI',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${total.round()}',
                  style: const TextStyle(
                    fontSize: 40,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '/ ${goal.round()} ml',
                  style: const TextStyle(fontSize: 15, color: AppTheme.muted),
                ),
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
              valueColor: const AlwaysStoppedAnimation(AppTheme.blue),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$count kali minum · ${(progress * 100).round()}% dari target harian',
            style: const TextStyle(fontSize: 13, color: AppTheme.muted),
          ),
        ],
      ),
    );
  }
}
