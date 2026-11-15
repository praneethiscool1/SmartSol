import 'package:flutter/material.dart';

import '../models/sensor_zone.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'foot_pressure_map.dart' show pressureColor;

/// One zone's current pressure: a colour bar on the left that follows the same
/// pressure scale as the foot map, the zone name, and the value in kPa.
class SensorReadingCard extends StatelessWidget {
  const SensorReadingCard({super.key, required this.zone, required this.value});

  final SensorZone zone;

  /// Internal 0-100 load index (shown as kPa).
  final double value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final safe = value.isFinite ? value.clamp(0.0, 100.0).toDouble() : 0.0;
    final ratio = safe / 100;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Pressure bar: fills from the bottom, coloured like the map.
          SizedBox(
            width: 6,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: ratio < 0.06 ? 0.06 : ratio,
                widthFactor: 1,
                child: ColoredBox(color: pressureColor(ratio)),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    zone.shortLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatLoad(value),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
