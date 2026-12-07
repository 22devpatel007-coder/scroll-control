import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ListRow extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool isLast;
  final double minHeight;

  const ListRow({
    super.key,
    required this.child,
    this.onTap,
    this.isLast = false,
    this.minHeight = 56,
  });

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: onTap != null && minHeight < AppTheme.touchTargetMin
            ? AppTheme.touchTargetMin
            : minHeight,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: child,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(
          height: AppTheme.borderWidth,
          thickness: AppTheme.borderWidth,
          color: AppTheme.divider,
        ),
        if (onTap != null)
          InkWell(
            onTap: onTap,
            child: content,
          )
        else
          content,
        if (isLast)
          const Divider(
            height: AppTheme.borderWidth,
            thickness: AppTheme.borderWidth,
            color: AppTheme.divider,
          ),
      ],
    );
  }
}
