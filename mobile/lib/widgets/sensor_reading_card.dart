import 'package:flutter/material.dart';

import '../models/sensor_zone.dart';
import '../utils/formatters.dart';

class SensorReadingCard extends StatelessWidget {
  const SensorReadingCard({super.key, required this.zone, required this.value});

  final SensorZone zone;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(zone.shortLabel, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(
            formatLoad(value),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
