import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../l10n/l10n.dart';

/// Intro column of the home screen: eyebrow, title, subtitle and the
/// "Continue training" button ([onStart] is `null` while the catalog has
/// no questions).
class HomeIntro extends StatelessWidget {
  const HomeIntro({super.key, required this.onStart});

  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Eyebrow(context.l10n.homeEyebrow),
      const SizedBox(height: 14),
      Text(
        context.l10n.homeTitle,
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      const SizedBox(height: 14),
      Text(
        context.l10n.homeSubtitle,
        style: TextStyle(
          color: context.colors.muted,
          fontSize: 15,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: onStart,
        icon: const Icon(Icons.arrow_forward_rounded, size: 20),
        label: Text(context.l10n.continueTraining),
      ),
    ],
  );
}

/// Completed/total questions and earned XP with the overall progress bar.
class HomeProgressPanel extends StatelessWidget {
  const HomeProgressPanel({
    super.key,
    required this.completed,
    required this.total,
    required this.points,
  });

  final int completed;
  final int total;
  final int points;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border.all(color: context.colors.border),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(context.l10n.statsEyebrow, color: context.colors.muted),
        const SizedBox(height: 22),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$completed',
                      style: const TextStyle(
                        fontSize: 48,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -3,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5, left: 5),
                      child: Text(
                        '/ $total',
                        style: TextStyle(
                          color: context.colors.muted,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            Icon(Icons.bolt_rounded, color: context.colors.accent),
            Text(
              '$points XP',
              style: TextStyle(
                color: context.colors.accent,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ProgressTrack(value: total == 0 ? 0 : completed / total),
        const SizedBox(height: 10),
        Text(
          context.l10n.statsCompletedLabel,
          style: TextStyle(color: context.colors.muted, fontSize: 12),
        ),
      ],
    ),
  );
}

/// AI-assisted free chat entry card; hidden together with the other AI
/// cards when AI is disabled.
class FreeChatCard extends StatelessWidget {
  const FreeChatCard({super.key});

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
      onTap: () => context.push('/chat/free'),
      child: Padding(
        padding: const EdgeInsets.all(DevmateSpacing.xl + 2),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.colors.accent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.chat_bubble_rounded,
                color: context.colors.accentInk,
                size: 24,
              ),
            ),
            const SizedBox(width: DevmateSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.freeChatTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: DevmateSpacing.xs),
                  Text(
                    context.l10n.freeChatCardSubtitle,
                    style: TextStyle(
                      color: context.colors.muted,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.colors.muted),
          ],
        ),
      ),
    ),
  );
}

/// AI-assisted topic creation entry card.
class CreateTopicCard extends StatelessWidget {
  const CreateTopicCard({super.key});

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
      onTap: () => context.push('/chat/create'),
      child: Padding(
        padding: const EdgeInsets.all(DevmateSpacing.xl + 2),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.colors.lavender,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: context.colors.accentInk,
                size: 24,
              ),
            ),
            const SizedBox(width: DevmateSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.createChatTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: DevmateSpacing.xs),
                  Text(
                    context.l10n.createChatCardSubtitle,
                    style: TextStyle(
                      color: context.colors.muted,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.colors.muted),
          ],
        ),
      ),
    ),
  );
}

/// Vacancy-based question generation entry card.
class VacancyCard extends StatelessWidget {
  const VacancyCard({super.key, required this.onTap});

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
        padding: const EdgeInsets.all(DevmateSpacing.xl + 2),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.colors.lavender,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.work_outline_rounded,
                color: context.colors.accentInk,
                size: 24,
              ),
            ),
            const SizedBox(width: DevmateSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.vacancyTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: DevmateSpacing.xs),
                  Text(
                    context.l10n.vacancyCardSubtitle,
                    style: TextStyle(
                      color: context.colors.muted,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.colors.muted),
          ],
        ),
      ),
    ),
  );
}
