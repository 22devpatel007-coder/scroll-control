import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Filled surface card used across Home, Usage, Projects, and Project detail.
class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppTheme.space16),
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusDialog);
    final content = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppTheme.touchTargetMin,
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );

    return Material(
      color: AppTheme.surface,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: content,
            )
          : content,
    );
  }
}
