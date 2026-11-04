import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../widgets/demo_banner.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key, required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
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
            Text(
              'Evidence-grounded explanations',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'These statements are generated from saved normalized indices and data-quality flags. They do not diagnose or recommend treatment.',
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
                      color: insight.caution ? const Color(0xFFFFF8E8) : null,
                      child: ListTile(
                        leading: Icon(
                          insight.caution
                              ? Icons.info_outline
                              : Icons.auto_awesome_outlined,
                        ),
                        title: Text(
                          insight.title,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(insight.message),
                      ),
                    ),
                  ),
          ],
        );
      },
    );
  }
}
