import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/demo_banner.dart';
import '../widgets/longitudinal_trend_chart.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key, required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final latest = controller.history.isEmpty
            ? null
            : controller.history.first;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: <Widget>[
            const DemoBanner(),
            const SizedBox(height: 18),

            // Longitudinal Trends Section
            LongitudinalTrendChart(history: controller.history),
            const SizedBox(height: 20),

            Text(
              'Evidence-grounded explanations',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'These statements are generated from recorded pressure data (simulated kPa) and data-quality flags. They do not diagnose or recommend treatment.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            if (latest == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Complete a simulated session to generate your first structured insight summary.',
                  ),
                ),
              )
            else
              ...controller
                  .insightsFor(latest)
                  .map(
                    (insight) => Card(
                      color: insight.caution
                          ? semantic.warningBackground
                          : null,
                      shape: insight.caution
                          ? RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: semantic.warningBorder),
                            )
                          : null,
                      child: ListTile(
                        leading: Icon(
                          insight.caution
                              ? Icons.info_outline
                              : Icons.auto_awesome_outlined,
                          color: insight.caution
                              ? semantic.warningText
                              : Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(
                          insight.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: insight.caution
                                ? semantic.warningText
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          insight.message,
                          style: TextStyle(
                            color: insight.caution
                                ? semantic.warningText.withValues(alpha: 0.9)
                                : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
          ],
        );
      },
    );
  }
}
