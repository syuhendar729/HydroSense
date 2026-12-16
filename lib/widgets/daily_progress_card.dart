import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

/// Kartu ringkasan target minum harian di halaman Beranda.
class DailyProgressCard extends StatelessWidget {
  const DailyProgressCard({
    super.key,
    required this.todayMl,
    required this.goalMl,
    required this.lastDrink,
  });

  final double todayMl;
  final double goalMl;
  final DrinkEntry? lastDrink;

  @override
  Widget build(BuildContext context) {
    final pct = (todayMl / goalMl).clamp(0.0, 1.0);
    final achieved = todayMl >= goalMl;
    final remainingGoal = (goalMl - todayMl).clamp(0.0, goalMl).round();

    var lastText = 'Belum ada';
    if (lastDrink != null) {
      final t = lastDrink!.time;
      final timeLabel = formatMinutes(t.hour * 60 + t.minute);
      lastText = '+${lastDrink!.ml.round()} ml · $timeLabel';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.card(const Color(0xFFF8FAFC), 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Target Harian',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: achieved
                      ? const Color(0xFFEAF8EE)
                      : const Color(0xFFE8F2FF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  achieved ? 'Tercapai!' : '${(pct * 100).round()}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: achieved
                        ? const Color(0xFF14532D)
                        : AppTheme.blue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${todayMl.round()}',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/ ${goalMl.round()} ml',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: AppTheme.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                achieved ? const Color(0xFF2FA55B) : AppTheme.blue,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _MiniStat('Minum Terakhir', lastText)),
              const SizedBox(width: 12),
              Expanded(
                child: _MiniStat(
                  'Sisa Target',
                  achieved ? '0 ml' : '$remainingGoal ml lagi',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: AppTheme.card(Colors.white, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}
