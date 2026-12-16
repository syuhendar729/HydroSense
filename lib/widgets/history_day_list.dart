import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

/// Header pemisah tiap hari pada halaman Riwayat.
class HistoryDayHeader extends StatelessWidget {
  const HistoryDayHeader({super.key, required this.title, required this.total});

  final String title;
  final double total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
          ),
          Text(
            'Total ${total.round()} ml',
            style: const TextStyle(fontSize: 13, color: AppTheme.muted),
          ),
        ],
      ),
    );
  }
}

/// Kartu daftar catatan minum dalam satu hari.
class HistoryDayCard extends StatelessWidget {
  const HistoryDayCard({super.key, required this.entries});

  final List<DrinkEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.card(),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 60, color: AppTheme.border),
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
                    child: const Icon(
                      Icons.water_drop_rounded,
                      size: 18,
                      color: AppTheme.blue,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      formatMinutes(
                        entries[i].time.hour * 60 + entries[i].time.minute,
                      ),
                      style: const TextStyle(fontSize: 15, color: AppTheme.ink),
                    ),
                  ),
                  Text(
                    '+${entries[i].ml.round()} ml',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tampilan kosong ketika belum ada riwayat minum.
class HistoryEmptyState extends StatelessWidget {
  const HistoryEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.water_drop_outlined, size: 48, color: Color(0xFFB8C4D3)),
          SizedBox(height: 12),
          Text(
            'Belum ada catatan minum',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.ink,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Minum dari botol HydroSense dan catatannya akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppTheme.muted),
          ),
        ],
      ),
    );
  }
}
