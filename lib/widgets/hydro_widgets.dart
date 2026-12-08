import 'package:flutter/material.dart';

import '../models.dart';
import '../services/hydration_controller.dart';

class _StatusStyle {
  const _StatusStyle(this.background, this.accent, this.onColor, this.icon,
      this.message);

  final Color background; // permukaan kartu (tonal)
  final Color accent; // warna bar / ikon
  final Color onColor; // teks, kontras tinggi di atas background
  final IconData icon;
  final String message;
}

const _styles = {
  DrinkStatus.harusMinum: _StatusStyle(
    Color(0xFFFFF1F0),
    Color(0xFFE5484D),
    Color(0xFF8E1B1F),
    Icons.warning_amber_rounded,
    'Kamu mulai kurang minum. Yuk minum segelas air sekarang.',
  ),
  DrinkStatus.cukupMinum: _StatusStyle(
    Color(0xFFFFF8E6),
    Color(0xFFF5A524),
    Color(0xFF7A4B00),
    Icons.water_drop_outlined,
    'Asupan airmu sudah cukup. Pertahankan ritmenya.',
  ),
  DrinkStatus.sangatCukupMinum: _StatusStyle(
    Color(0xFFEAF8EE),
    Color(0xFF2FA55B),
    Color(0xFF14532D),
    Icons.check_circle_outline_rounded,
    'Hidrasi sangat baik. Terus pertahankan!',
  ),
};

/// Kartu status minum: ikon + label (tidak hanya warna), angka rata-rata
/// yang besar, bar progres dengan penanda ambang, dan pesan singkat.
class StatusCard extends StatelessWidget {
  const StatusCard({
    super.key,
    required this.status,
    required this.averagePerHour,
  });

  final DrinkStatus status;
  final double averagePerHour;

  // Skala bar: 0 .. 130 ml/jam, ambang di 70 dan 100.
  static const _scaleMax = 130.0;

  @override
  Widget build(BuildContext context) {
    final st = _styles[status]!;
    final avg = averagePerHour.round();

    return Semantics(
      container: true,
      label: 'Status minum: ${status.label}. '
          'Rata-rata $avg mililiter per jam. ${st.message}',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: st.background,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: st.accent.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: st.accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(st.icon, color: st.onColor, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STATUS MINUM',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.1,
                            color: st.onColor.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 2),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            status.label,
                            key: ValueKey(status),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: st.onColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$avg',
                            style: TextStyle(
                              fontSize: 44,
                              height: 1,
                              fontWeight: FontWeight.w700,
                              color: st.onColor,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'ml/jam',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: st.onColor.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'rata-rata ${HydrationController.avgWindowHours} jam terakhir',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: st.onColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _ThresholdBar(value: averagePerHour / _scaleMax, style: st),
              const SizedBox(height: 18),
              Text(
                st.message,
                style: TextStyle(fontSize: 14, height: 1.35, color: st.onColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bar progres dengan penanda ambang 70 dan 100 ml/jam.
class _ThresholdBar extends StatelessWidget {
  const _ThresholdBar({required this.value, required this.style});

  final double value; // 0..1 pada skala bar
  final _StatusStyle style;

  @override
  Widget build(BuildContext context) {
    const max = StatusCard._scaleMax;
    final t1 = HydrationController.enoughPerHour / max;
    final t2 = HydrationController.veryEnoughPerHour / max;
    final labelStyle = TextStyle(
      fontSize: 11,
      color: style.onColor.withValues(alpha: 0.7),
    );

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      Widget tick(double f) => Positioned(
            left: w * f - 1,
            top: 0,
            bottom: 0,
            child: Container(
              width: 2,
              color: style.onColor.withValues(alpha: 0.35),
            ),
          );
      Widget label(double f, String text) => Positioned(
            left: (w * f - 14).clamp(0.0, w - 28),
            child: SizedBox(
              width: 28,
              child: Text(text, textAlign: TextAlign.center, style: labelStyle),
            ),
          );

      return Column(
        children: [
          SizedBox(
            height: 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: style.accent.withValues(alpha: 0.18),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: value.clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOut,
                    builder: (_, v, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: v,
                        heightFactor: 1,
                        child: ColoredBox(color: style.accent),
                      ),
                    ),
                  ),
                  tick(t1),
                  tick(t2),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 14,
            child: Stack(
              children: [
                label(t1, '${HydrationController.enoughPerHour.round()}'),
                label(t2, '${HydrationController.veryEnoughPerHour.round()}'),
              ],
            ),
          ),
        ],
      );
    });
  }
}

/// Botol kaca 3D (digambar lewat kode) yang terisi sesuai [fraction] (0..1).
class BottleView extends StatelessWidget {
  const BottleView({super.key, required this.fraction});

  final double fraction;

  static const width = 130.0;
  static const bodyHeight = 300.0;

  /// Ruang tambahan di bawah botol untuk bayangan lantai.
  static const shadowExtra = 16.0;

  /// Posisi permukaan air saat penuh, sebagai pecahan tinggi botol dari atas.
  /// Dipakai juga oleh [LevelMeter] agar skalanya sejajar dengan botol.
  static const fillTop = 0.22;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: fraction.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => CustomPaint(
        size: const Size(width, bodyHeight + shadowExtra),
        painter: _BottlePainter(value),
      ),
    );
  }
}

class _BottlePainter extends CustomPainter {
  _BottlePainter(this.fraction);

  final double fraction;

  // Warna air; ganti di sini bila ingin warna lain (mis. merah muda).
  static const _waterTop = Color(0xFF7CC8FF);
  static const _waterBottom = Color(0xFF2B79E0);
  static const _waterSurface = Color(0xFFCBE9FF);

  Path _bodyPath(double w, double h) => Path()
    ..moveTo(0.34 * w, 0.08 * h)
    ..lineTo(0.34 * w, 0.16 * h)
    ..cubicTo(0.34 * w, 0.25 * h, 0.03 * w, 0.22 * h, 0.03 * w, 0.37 * h)
    ..lineTo(0.03 * w, 0.94 * h)
    ..quadraticBezierTo(0.03 * w, h, 0.12 * w, h)
    ..lineTo(0.88 * w, h)
    ..quadraticBezierTo(0.97 * w, h, 0.97 * w, 0.94 * h)
    ..lineTo(0.97 * w, 0.37 * h)
    ..cubicTo(0.97 * w, 0.22 * h, 0.66 * w, 0.25 * h, 0.66 * w, 0.16 * h)
    ..lineTo(0.66 * w, 0.08 * h)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height - BottleView.shadowExtra;
    final bounds = Rect.fromLTWH(0, 0, w, h);
    final body = _bodyPath(w, h);

    // Bayangan lantai
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h + 5), width: w * 0.8, height: 12),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Kaca
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(colors: [
          Color(0x2EA9D2FF),
          Color(0x0FFFFFFF),
          Color(0x26A9D2FF),
        ]).createShader(bounds),
    );

    canvas.save();
    canvas.clipPath(body);

    // Air
    if (fraction > 0.005) {
      final top = h * BottleView.fillTop;
      final liquidTop = top + (h - top) * (1 - fraction);
      final liquid = Rect.fromLTRB(0, liquidTop, w, h);
      canvas.drawRect(
        liquid,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_waterTop, _waterBottom],
          ).createShader(liquid),
      );
      // Permukaan air (elips) memberi kesan kedalaman
      canvas.drawOval(
        Rect.fromLTRB(0, liquidTop - 6, w, liquidTop + 6),
        Paint()..color = _waterSurface.withValues(alpha: 0.9),
      );
    }

    // Bayangan silinder: tepi gelap, tengah terang
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0x3D000000),
            Color(0x10000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x1C000000),
            Color(0x47000000),
          ],
          stops: [0, 0.1, 0.28, 0.6, 0.88, 1],
        ).createShader(bounds),
    );
    // Bagian bawah sedikit lebih gelap
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0x00000000), Color(0x22000000)],
          stops: [0, 0.8, 1],
        ).createShader(bounds),
    );

    // Kilap utama (kiri) dan pantulan (kanan)
    final hl1 = RRect.fromLTRBR(
        0.12 * w, 0.33 * h, 0.21 * w, 0.90 * h, Radius.circular(0.045 * w));
    canvas.drawRRect(
      hl1,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.8),
            Colors.white.withValues(alpha: 0.08),
          ],
        ).createShader(hl1.outerRect),
    );
    final hl2 = RRect.fromLTRBR(
        0.80 * w, 0.38 * h, 0.84 * w, 0.86 * h, Radius.circular(0.02 * w));
    canvas.drawRRect(
      hl2,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.3),
            Colors.white.withValues(alpha: 0.03),
          ],
        ).createShader(hl2.outerRect),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0.11 * w, 0.34 * h)
        ..quadraticBezierTo(0.14 * w, 0.265 * h, 0.30 * w, 0.235 * h),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.6
        ..color = Colors.white.withValues(alpha: 0.65),
    );
    canvas.restore();

    // Garis tepi kaca
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0x808FA8C4),
    );

    // Cincin leher
    final collar = RRect.fromLTRBR(
        0.30 * w, 0.072 * h, 0.70 * w, 0.105 * h, const Radius.circular(4));
    canvas.drawRRect(collar, _metal(collar.outerRect, light: true));

    // Tutup bergerigi
    final cap = RRect.fromLTRBR(
        0.28 * w, 0, 0.72 * w, 0.08 * h, const Radius.circular(6));
    canvas.drawRRect(cap, _metal(cap.outerRect));
    final ridge = Paint()
      ..strokeWidth = 1
      ..color = const Color(0x1F000000);
    for (var i = 1; i < 10; i++) {
      final x = cap.left + cap.width * i / 10;
      canvas.drawLine(Offset(x, 0.014 * h), Offset(x, 0.066 * h), ridge);
    }
    canvas.drawRRect(
      RRect.fromLTRBR(0.31 * w, 0.006 * h, 0.69 * w, 0.016 * h,
          const Radius.circular(3)),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  Paint _metal(Rect r, {bool light = false}) => Paint()
    ..shader = LinearGradient(
      colors: light
          ? const [
              Color(0xFF9AA8B4),
              Color(0xFFE3EAF0),
              Color(0xFFB4C0CB),
              Color(0xFF7C8A96),
            ]
          : const [
              Color(0xFF3F505C),
              Color(0xFF8FA1AE),
              Color(0xFF55656F),
              Color(0xFF2E3B44),
            ],
      stops: const [0, 0.3, 0.7, 1],
    ).createShader(r);

  @override
  bool shouldRepaint(_BottlePainter old) => old.fraction != fraction;
}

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
  static const _muted = Color(0xFF6B7A8C);

  @override
  Widget build(BuildContext context) {
    const total = BottleView.bodyHeight + BottleView.shadowExtra;
    const top = BottleView.bodyHeight * BottleView.fillTop;
    const barH = BottleView.bodyHeight - top;
    final f = fraction.clamp(0.0, 1.0);
    final fillH = barH * f;
    final chipTop =
        (top + barH - fillH - 17).clamp(top - 4, top + barH - 30).toDouble();

    return SizedBox(
      width: width,
      height: total,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: top - 22,
            child: Text(
              'Max ${maxMl.round()} ml',
              style: const TextStyle(fontSize: 11, color: _muted),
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
                          colors: [Color(0xFF7CC8FF), Color(0xFF2B79E0)],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(painter: _TicksPainter(maxMl ~/ 100)),
                  ),
                  Positioned(
                    left: 2,
                    top: 4,
                    bottom: 4,
                    width: 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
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
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 5,
                  height: 1.5,
                  color: const Color(0xFF2B79E0),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                      const Text('Sisa',
                          style: TextStyle(fontSize: 9, color: _muted)),
                      Text(
                        remainingMl == null
                            ? '-- ml'
                            : '${remainingMl!.round()} ml',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2A37),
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

/// Indikator baterai perangkat.
class BatteryIndicator extends StatelessWidget {
  const BatteryIndicator({super.key, required this.percent});

  final int? percent;

  static const _outline = Color(0xFF90A4AE);

  @override
  Widget build(BuildContext context) {
    final p = percent;
    final fill = p == null
        ? Colors.transparent
        : p <= 20
            ? const Color(0xFFFF9C9C)
            : p <= 50
                ? const Color(0xFFFFD27D)
                : const Color(0xFF7ED9A0);

    return Semantics(
      label: p == null ? 'Baterai tidak diketahui' : 'Baterai $p persen',
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Baterai',
                style: TextStyle(fontSize: 11, color: Color(0xFF6B7A8C))),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 46,
                  height: 22,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: _outline, width: 1.5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: ((p ?? 0) / 100).clamp(0.0, 1.0),
                            heightFactor: 1,
                            child: ColoredBox(color: fill),
                          ),
                        ),
                        Text(
                          p == null ? '--' : '$p%',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1F2A37),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: 3,
                  height: 9,
                  decoration: const BoxDecoration(
                    color: _outline,
                    borderRadius:
                        BorderRadius.horizontal(right: Radius.circular(2)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
