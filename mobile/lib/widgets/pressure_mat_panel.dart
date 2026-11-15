import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A dark "pressure mat" panel, like the display of a real plantar-pressure
/// instrument: a faint grid of sensor dots behind the content. It is dark in
/// both light and dark app themes so the pressure colours always read the
/// same way. Everything inside it resolves the dark theme.
class PressureMatPanel extends StatelessWidget {
  const PressureMatPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final mat = AppSemanticColors.dark;
    return Theme(
      data: AppTheme.matTheme,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mat.matBackground,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF223140)),
          ),
          child: CustomPaint(
            painter: _SensorGridPainter(dotColor: mat.matGrid),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class _SensorGridPainter extends CustomPainter {
  const _SensorGridPainter({required this.dotColor});

  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 18.0;
    final paint = Paint()..color = dotColor;
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SensorGridPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor;
}
