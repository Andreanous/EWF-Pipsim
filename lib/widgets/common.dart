import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';

/// Badge pill seragam (ala Tailwind rounded-full px-2 py-0.5 text-xs font-semibold).
class TintedPill extends StatelessWidget {
  final String text;
  final Color color;
  final double fontSize;
  final IconData? icon;
  final bool uppercase;
  const TintedPill({
    super.key,
    required this.text,
    required this.color,
    this.fontSize = 11,
    this.icon,
    this.uppercase = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize + 1, vertical: fontSize * 0.27),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 3, color: color),
            SizedBox(width: fontSize * 0.4),
          ],
          Text(
            uppercase ? text.toUpperCase() : text,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill perubahan harga: "+19 • +0.08%" dengan warna naik/turun.
class ChangePill extends StatelessWidget {
  final double change;
  final double changePct;
  final int decimals;
  const ChangePill({
    super.key,
    required this.change,
    required this.changePct,
    this.decimals = 2,
  });

  @override
  Widget build(BuildContext context) {
    final color = change > 0
        ? AppColors.up
        : change < 0
            ? AppColors.down
            : AppColors.neutral;
    return TintedPill(
      text: '${Fmt.signed(change, decimals: decimals)} • ${Fmt.pct(changePct)}',
      color: color,
      fontSize: 12,
    );
  }
}
