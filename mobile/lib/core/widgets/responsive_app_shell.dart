import 'package:flutter/material.dart';
import '../theme/soft_modern_theme.dart';

/// Global application container.
/// Allows the full width of the screen on desktop so responsive desktop
/// layouts (sidebars, multi-column grids) can render natively.
class ResponsiveAppShell extends StatelessWidget {
  final Widget child;

  const ResponsiveAppShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SoftModernTheme.creamBackground,
      child: child,
    );
  }
}
