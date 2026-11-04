import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final textStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: semantic.demoBadgeText,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.25,
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 7 : 10),
      decoration: BoxDecoration(
        color: semantic.demoBadgeBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: semantic.demoBadgeBorder),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.science_outlined,
            color: semantic.demoBadgeText,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              compact
                  ? 'DEMO / SIMULATED DATA'
                  : 'DEMO / SIMULATED DATA — NOT REAL SENSOR MEASUREMENTS',
              style: textStyle,
            ),
          ),
        ],
      ),
    );
  }
}
