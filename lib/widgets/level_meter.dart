import 'package:flutter/material.dart';

import '../theme.dart';
import 'bottle_view.dart';

/// Meteran vertikal di sisi botol. Skala 0..max sejajar dengan isi botol.
class LevelMeter extends StatelessWidget {
  const LevelMeter({
    super.key,
    required this.fraction,
    required this.maxMl,
    required this.remainingMl,
  });

  final double fraction;
  final double maxMl;
  final double? remainingMl;

  static const width = 80.0;
  static const _barWidth = 12.0;

  @override
  Widget build(BuildContext context) {
    const total = BottleView.bodyHeight + BottleView.shadowExtra;
    const top = BottleView.bodyHeight * BottleView.fillTop;
    const barH = BottleView.bodyHeight - top;
    final f = fraction.clamp(0.0, 1.0);
    final fillH = barH * f;
    final chipTop = (top + barH - fillH - 17)
        .clamp(top - 4, top + barH - 30)
        .toDouble();

    return SizedBox(
      width: width,
      height: total,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: top - 22,
            child: Text(
              '${maxMl.round()} ml',
              style: const TextStyle(fontSize: 11, color: AppTheme.muted),
            ),
          ),
          Positioned(
            left: 0,
            top: top,
            width: _barWidth,
            height: barH,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFE6EEF8),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD3DFEE)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      height: fillH,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF7CC8FF), AppTheme.blue],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(painter: _TicksPainter(maxMl ~/ 100)),
                  ),
                ],
              ),
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            left: _barWidth,
            top: chipTop,
            child: Row(
              children: [
                Container(width: 5, height: 1.5, color: AppTheme.blue),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFD3DFEE)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sisa',
                        style: TextStyle(fontSize: 9, color: AppTheme.muted),
                      ),
                      Text(
                        remainingMl == null
                            ? '-- ml'
                            : '${remainingMl!.round()} ml',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TicksPainter extends CustomPainter {
  _TicksPainter(this.segments);

  final int segments;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.7);
    for (var i = 1; i < segments; i++) {
      final y = size.height * i / segments;
      canvas.drawLine(Offset(size.width - 5, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) => old.segments != segments;
}
