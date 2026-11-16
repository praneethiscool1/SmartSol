import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';

class RecoveryCard extends StatelessWidget {
  const RecoveryCard({super.key, required this.controller});
  final SessionController controller;
  @override
  Widget build(BuildContext context) {
    final draft = controller.recoverableDraft;
    if (draft == null) return const SizedBox.shrink();
    final busy = controller.phase == SessionPhase.saving;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Interrupted recording found',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${draft.frames.length} frames were checkpointed. Save them as an interrupted session or discard them before starting again. Up to five seconds after the last checkpoint may be missing.',
            ),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          await controller.saveRecovery();
                        },
                  child: const Text('Save recovered session'),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final discard = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Discard recovered recording?'),
                              content: const Text(
                                'This removes only the interrupted draft, not your saved history.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Keep'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Discard'),
                                ),
                              ],
                            ),
                          );
                          if (discard == true) {
                            await controller.discardRecovery();
                          }
                        },
                  child: const Text('Discard'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
