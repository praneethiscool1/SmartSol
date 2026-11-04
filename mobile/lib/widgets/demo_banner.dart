import 'package:flutter/material.dart';

class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: const Color(0xFF704B00),
      fontWeight: FontWeight.w800,
      letterSpacing: 0.25,
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 7 : 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF0C36C)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.science_outlined,
            color: Color(0xFF9B6500),
            size: 20,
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
