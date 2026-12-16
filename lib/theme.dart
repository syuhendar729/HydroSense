import 'package:flutter/material.dart';

/// Warna dan dekorasi bersama agar tema seluruh halaman seragam.
abstract final class AppTheme {
  static const ink = Color(0xFF1F2A37);
  static const muted = Color(0xFF6B7A8C);
  static const blue = Color(0xFF2B79E0);
  static const border = Color(0xFFE3EAF3);
  static const surfaceSoft = Color(0xFFF4F8FE);
  static const danger = Color(0xFFD92D20);

  static BoxDecoration card([Color color = Colors.white, double radius = 20]) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border),
    );
  }
}
