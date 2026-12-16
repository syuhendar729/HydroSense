import 'package:flutter/material.dart';

import '../theme.dart';
import 'bottle_view.dart';
import 'connect_slide.dart';

/// Slide kalibrasi titik botol kosong atau botol penuh.
class BottleSlide extends StatelessWidget {
  const BottleSlide({
    super.key,
    required this.fraction,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.busy,
    required this.done,
    required this.enabled,
    required this.onAction,
    required this.secondaryLabel,
    this.liveMl,
    this.summaryText,
    this.onSecondary,
  });

  final double fraction;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final bool busy;
  final bool done;
  final bool enabled;
  final VoidCallback onAction;
  final VoidCallback? onSecondary;
  final String secondaryLabel;
  final double? liveMl;
  final String? summaryText;

  @override
  Widget build(BuildContext context) {
    return CenteredSlide(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 210,
              height: 210,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0xFFE8F2FF), Color(0x00E8F2FF)],
                ),
              ),
            ),
            BottleView(fraction: fraction),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            if (done) ...[
              const SizedBox(width: 8),
              const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 22),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, color: AppTheme.muted),
        ),
        if (liveMl != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: AppTheme.card(AppTheme.surfaceSoft, 12),
            child: Text(
              'Berat terbaca: ${liveMl!.round()} g (${(liveMl! / 1000).toStringAsFixed(2)} L)',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
        if (summaryText != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F7FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD6E6FB)),
            ),
            child: Text(
              summaryText!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.blue,
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: enabled && !busy ? onAction : null,
            style: slideButtonStyle(),
            child: Text(buttonLabel),
          ),
        ),
        if (onSecondary != null) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy ? null : onSecondary,
            child: Text(secondaryLabel),
          ),
        ],
      ],
    );
  }
}
