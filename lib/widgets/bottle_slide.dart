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
    this.badgeText,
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
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return CenteredSlide(
      children: [
        _BottleHero(fraction: fraction),
        const SizedBox(height: 18),
        _SlideTitle(title: title, done: done),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, color: AppTheme.muted),
        ),
        if (badgeText != null) ...[
          const SizedBox(height: 12),
          _ValueBadge(text: badgeText!, locked: done),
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

class _BottleHero extends StatelessWidget {
  const _BottleHero({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Stack(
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
    );
  }
}

class _SlideTitle extends StatelessWidget {
  const _SlideTitle({required this.title, required this.done});

  final String title;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Row(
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
    );
  }
}

class _ValueBadge extends StatelessWidget {
  const _ValueBadge({required this.text, required this.locked});

  final String text;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: locked ? const Color(0xFFF0F7FF) : AppTheme.surfaceSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: locked ? const Color(0xFFD6E6FB) : AppTheme.border,
        ),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: locked ? AppTheme.blue : AppTheme.ink,
        ),
      ),
    );
  }
}
