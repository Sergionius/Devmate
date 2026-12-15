import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../features/catalog/domain/entities/interview_topic.dart';
import '../../../../features/catalog/presentation/widgets/topic_icon.dart';
import '../../../../l10n/l10n.dart';

/// Library tile of one topic: number, icon, title, description and the
/// per-topic progress bar with the completed counter.
class TopicTile extends StatelessWidget {
  const TopicTile({
    super.key,
    required this.topic,
    required this.number,
    required this.completed,
    required this.onTap,
  });

  final InterviewTopic topic;
  final int number;
  final int completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: DevmateRadii.cardBorder,
      side: BorderSide(color: context.colors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: DevmatePressable(
      borderRadius: DevmateRadii.cardBorder,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(DevmateSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  number.toString().padLeft(2, '0'),
                  style: TextStyle(
                    color: context.colors.muted,
                    fontSize: 12,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Icon(
                  iconForTopic(topic.id),
                  color: completed == topic.questions.length
                      ? context.colors.accent
                      : context.colors.lavender,
                  size: 20,
                ),
              ],
            ),
            const Spacer(),
            Text(
              topic.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 2),
            Text(
              topic.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: DevmateSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: ProgressTrack(
                    value: topic.questions.isEmpty
                        ? 0
                        : completed / topic.questions.length,
                  ),
                ),
                const SizedBox(width: DevmateSpacing.lg),
                Text(
                  '$completed/${topic.questions.length}',
                  style: TextStyle(
                    color: context.colors.muted,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(width: DevmateSpacing.xs),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 15,
                  color: context.colors.muted,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Last library tile: creates a new user topic.
class AddTopicTile extends StatelessWidget {
  const AddTopicTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: DevmateRadii.cardBorder,
      side: BorderSide(color: context.colors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: DevmatePressable(
      borderRadius: DevmateRadii.cardBorder,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(DevmateSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.add_circle_outline_rounded,
              color: context.colors.accent,
            ),
            const Spacer(),
            Text(
              context.l10n.createAddTopic,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Spacer(),
            Icon(Icons.arrow_outward_rounded, color: context.colors.muted),
          ],
        ),
      ),
    ),
  );
}
