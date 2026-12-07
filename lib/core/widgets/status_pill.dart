import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class StatusPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color iconColor;

  const StatusPill({
    super.key,
    required this.label,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.space12,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: AppTheme.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusChip),
          border: Border.all(
            color: AppTheme.border,
            width: AppTheme.borderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: AppTheme.space4),
            Text(label, style: AppTheme.pill),
          ],
        ),
      ),
    );
  }
}
