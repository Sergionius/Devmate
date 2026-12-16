import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';

/// Side-by-side answer panel of the comparison step: the user's draft or
/// the highlighted reference answer.
class AnswerCard extends StatelessWidget {
  const AnswerCard({
    super.key,
    required this.label,
    required this.text,
    this.highlight = false,
  });

  final String label;
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: highlight ? context.colors.surfaceRaised : context.colors.surface,
      border: Border.all(
        color: highlight
            ? context.colors.accent.withValues(alpha: 0.55)
            : context.colors.border,
      ),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(
          label,
          color: highlight ? context.colors.accent : context.colors.muted,
        ),
        const SizedBox(height: 12),
        SelectableText(
          text,
          style: const TextStyle(fontSize: 16, height: 1.55),
        ),
      ],
    ),
  );
}
