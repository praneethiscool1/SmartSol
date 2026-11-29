import 'package:flutter/material.dart';

import 'foot_pressure_map.dart' show pressureColor;

/// Colour scale for the foot map, labelled in simulated demo kPa (0–400).
class PressureLegend extends StatelessWidget {
  const PressureLegend({super.key, this.isSimulated = true});

  final bool isSimulated;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 11,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          isSimulated ? 'Simulated pressure (kPa)' : 'Load index (0-100)',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 6),
        Container(
          height: 10,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                for (var i = 0; i <= 8; i++) pressureColor(i / 8),
              ],
            ),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('0', style: labelStyle),
            for (final value
                in isSimulated ? [100, 200, 300, 400] : [25, 50, 75, 100])
              Text(value.toString(), style: labelStyle),
          ],
        ),
      ],
    );
  }
}
