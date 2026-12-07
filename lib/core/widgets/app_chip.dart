import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AppChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color? borderColor;

  const AppChip({
    super.key,
    required this.label,
    required this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space8,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: AppTheme.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusChip),
        border: Border.all(
          color: borderColor ?? color,
          width: AppTheme.borderWidth,
        ),
      ),
      child: Text(
        label,
        style: AppTheme.label.copyWith(color: color),
      ),
    );
  }
}
