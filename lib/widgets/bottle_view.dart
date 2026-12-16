import 'package:flutter/material.dart';

/// Ilustrasi botol dengan animasi tinggi permukaan air.
class BottleView extends StatelessWidget {
  const BottleView({super.key, required this.fraction});

  final double fraction;

  static const width = 130.0;
  static const bodyHeight = 300.0;
  static const shadowExtra = 16.0;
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

  void _paintHighlight(Canvas c, RRect rr, double topAlpha, double botAlpha) {
    c.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: topAlpha),
            Colors.white.withValues(alpha: botAlpha),
          ],
        ).createShader(rr.outerRect),
    );
  }

  Paint _metal(Rect r, {bool light = false}) =>
      Paint()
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
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height - BottleView.shadowExtra;
    final bounds = Rect.fromLTWH(0, 0, w, h);
    final body = _bodyPath(w, h);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h + 5), width: w * 0.8, height: 12),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x2EA9D2FF), Color(0x0FFFFFFF), Color(0x26A9D2FF)],
        ).createShader(bounds),
    );

    canvas.save();
    canvas.clipPath(body);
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
      canvas.drawOval(
        Rect.fromLTRB(0, liquidTop - 6, w, liquidTop + 6),
        Paint()..color = _waterSurface.withValues(alpha: 0.9),
      );
    }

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
    _paintHighlight(
      canvas,
      RRect.fromLTRBR(
        0.12 * w,
        0.33 * h,
        0.21 * w,
        0.90 * h,
        Radius.circular(0.045 * w),
      ),
      0.8,
      0.08,
    );
    _paintHighlight(
      canvas,
      RRect.fromLTRBR(
        0.80 * w,
        0.38 * h,
        0.84 * w,
        0.86 * h,
        Radius.circular(0.02 * w),
      ),
      0.3,
      0.03,
    );
    canvas.restore();

    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0x808FA8C4),
    );

    final collar = RRect.fromLTRBR(
      0.30 * w,
      0.072 * h,
      0.70 * w,
      0.105 * h,
      const Radius.circular(4),
    );
    canvas.drawRRect(collar, _metal(collar.outerRect, light: true));

    final cap = RRect.fromLTRBR(
      0.28 * w,
      0,
      0.72 * w,
      0.08 * h,
      const Radius.circular(6),
    );
    canvas.drawRRect(cap, _metal(cap.outerRect));
    final ridge = Paint()
      ..strokeWidth = 1
      ..color = const Color(0x1F000000);
    for (var i = 1; i < 10; i++) {
      final x = cap.left + cap.width * i / 10;
      canvas.drawLine(Offset(x, 0.014 * h), Offset(x, 0.066 * h), ridge);
    }
  }

  @override
  bool shouldRepaint(_BottlePainter old) => old.fraction != fraction;
}
