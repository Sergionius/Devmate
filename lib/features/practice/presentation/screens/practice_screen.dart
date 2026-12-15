import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../../../training/presentation/cubit/training_cubit.dart';
import '../../../training/presentation/cubit/training_state.dart';
import '../cubit/practice_cubit.dart';
import '../cubit/practice_state.dart';
import '../widgets/answer_card.dart';

/// Practice session for one topic: answer, compare with the reference,
/// consolidate, and move on.
///
/// The session stages live in the screen-scoped [PracticeCubit]; this
/// screen owns only the text controllers, scrolling, focus, and
/// navigation. Answer records go through the shared progress repository,
/// so a saved score is immediately visible in the training cubit.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
    super.key,
    required this.topic,
    required this.initialIndex,
    required this.training,
    required this.answerRecorder,
    this.aiDisabled = false,
  });

  final InterviewTopic topic;
  final int initialIndex;
  final TrainingCubit training;
  final QuestionAnswerRecorder answerRecorder;

  final bool aiDisabled;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late final PracticeCubit _cubit;
  final _answer = TextEditingController();
  final _rewrite = TextEditingController();
  final _scroll = ScrollController();
  bool _hasAnswer = false;
  bool _hasRewrite = false;

  @override
  void initState() {
    super.initState();
    _cubit = PracticeCubit(
      topic: widget.topic,
      initialIndex: widget.initialIndex,
      answerRecorder: widget.answerRecorder,
    );
    _answer.addListener(_onAnswerChanged);
    _rewrite.addListener(_onRewriteChanged);
  }

  void _onAnswerChanged() =>
      setState(() => _hasAnswer = _answer.text.trim().isNotEmpty);
  void _onRewriteChanged() =>
      setState(() => _hasRewrite = _rewrite.text.trim().isNotEmpty);

  @override
  void dispose() {
    _cubit.close();
    _answer.dispose();
    _rewrite.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _finish(bool knewAnswer) async {
    final saved = await _cubit.submitAssessment(knewAnswer: knewAnswer);
    if (!mounted) return;
    if (saved.isSuccess) {
      _scrollToTop();
    } else {
      showDevmateNotice(
        context,
        context.l10n.answerSaveError,
        kind: DevmateNoticeKind.error,
      );
    }
  }

  Future<void> _discussWithAi(String draft) async {
    await context.push(
      '/chat/question/${widget.topic.id}/${_cubit.state.index}',
      extra: draft,
    );
    if (!mounted ||
        widget.training.state.progress.scoreFor(_cubit.question) != 10) {
      return;
    }
    _cubit.completeFromChat();
    _scrollToTop();
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _next() {
    if (!_cubit.hasNext) {
      Navigator.of(context).pop();
      return;
    }
    _cubit.advance();
    _answer.clear();
    _rewrite.clear();
    setState(() {
      _hasAnswer = false;
      _hasRewrite = false;
    });
    _scrollToTop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.topic.title),

      automaticallyImplyLeading: !kIsWeb,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Scrollbar(
          controller: _scroll,
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 40),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Eyebrow(
                      context.l10n.questionProgress(
                        _cubit.state.index + 1,
                        widget.topic.questions.length,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.bolt_rounded,
                    color: context.colors.accent,
                    size: 19,
                  ),
                  BlocBuilder<TrainingCubit, TrainingState>(
                    bloc: widget.training,
                    builder: (context, trainingState) => Text(
                      '${trainingState.progress.points} XP',
                      style: TextStyle(
                        color: context.colors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ProgressTrack(
                value: (_cubit.state.index + 1) / widget.topic.questions.length,
              ),
              const SizedBox(height: 40),
              BlocBuilder<PracticeCubit, PracticeState>(
                bloc: _cubit,
                builder: (context, state) {
                  final question = widget.topic.questions[state.index];
                  return Column(
                    children: [
                      SelectableText(
                        question.prompt,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontSize: 28, height: 1.22),
                      ),
                      const SizedBox(height: 28),
                      if (state.stage == PracticeStage.answer)
                        ..._answerStage(state)
                      else if (state.stage == PracticeStage.compare)
                        ..._compareStage(state, question)
                      else if (state.stage == PracticeStage.rewrite)
                        ..._rewriteStage(state)
                      else
                        ..._finishedStage(state),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _answerStage(PracticeState state) => [
    Eyebrow(context.l10n.stepYourAnswer, color: context.colors.muted),
    const SizedBox(height: 10),
    Text(
      context.l10n.yourAnswerHint,
      style: TextStyle(color: context.colors.muted, height: 1.5),
    ),
    const SizedBox(height: 20),
    TextField(
      key: const Key('answer-field'),
      controller: _answer,
      maxLines: 6,
      minLines: 4,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
      textCapitalization: TextCapitalization.sentences,
      decoration: devmateFieldDecoration(
        context,
        label: context.l10n.yourAnswerLabel,
        hint: context.l10n.answerPlaceholder,
        alignLabelWithHint: true,
      ),
    ),
    const SizedBox(height: 20),
    FilledButton(
      onPressed: _hasAnswer
          ? () {
              FocusScope.of(context).unfocus();
              _cubit.startComparison();
              _scrollToTop();
            }
          : null,
      child: Text(context.l10n.compareWithReference),
    ),
    const SizedBox(height: 12),
    DevmateAiVisibility(
      aiDisabled: widget.aiDisabled,
      topGap: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        onPressed: () => _discussWithAi(_answer.text),
        icon: const Icon(Icons.chat_rounded, size: 20),
        label: Text(context.l10n.discussWithAi),
      ),
    ),
  ];

  List<Widget> _compareStage(PracticeState state, InterviewQuestion question) =>
      [
        Eyebrow(context.l10n.stepComparison, color: context.colors.muted),
        const SizedBox(height: 16),
        AnswerCard(label: context.l10n.yourAnswerEyebrow, text: _answer.text),
        const SizedBox(height: 12),
        AnswerCard(
          label: context.l10n.referenceAnswerEyebrow,
          text: question.answer,
          highlight: true,
        ),
        const SizedBox(height: 26),
        Text(
          context.l10n.howCloseQuestion,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: state.saving ? null : () => _finish(true),
            icon: const Icon(Icons.check_rounded),
            label: Text(context.l10n.knewAnswerXp),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: state.saving
                ? null
                : () {
                    _cubit.startRewrite();
                    _scrollToTop();
                  },
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.l10n.needsRepeat),
          ),
        ),
        const SizedBox(height: 10),

        DevmateAiVisibility(
          aiDisabled: widget.aiDisabled,
          topGap: const EdgeInsets.only(top: 10),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _discussWithAi(_answer.text),
              icon: const Icon(Icons.chat_rounded, size: 20),
              label: Text(context.l10n.discussWithAi),
            ),
          ),
        ),
      ];

  List<Widget> _rewriteStage(PracticeState state) => [
    Eyebrow(context.l10n.stepConsolidation),
    const SizedBox(height: 12),
    Text(
      context.l10n.consolidationHint,
      style: TextStyle(color: context.colors.muted, height: 1.5),
    ),
    const SizedBox(height: 20),
    TextField(
      key: const Key('rewrite-field'),
      controller: _rewrite,
      maxLines: 6,
      minLines: 4,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
      textCapitalization: TextCapitalization.sentences,
      decoration: devmateFieldDecoration(
        context,
        label: context.l10n.whatToRemember,
        hint: context.l10n.writeEssencePlaceholder,
        alignLabelWithHint: true,
      ),
    ),
    const SizedBox(height: 20),
    FilledButton(
      onPressed: _hasRewrite && !state.saving ? () => _finish(false) : null,
      child: Text(context.l10n.consolidateXp),
    ),
    TextButton(
      onPressed: () {
        _cubit.backToComparison();
        _scrollToTop();
      },
      child: Text(context.l10n.viewReferenceAgain),
    ),
    const SizedBox(height: 12),

    DevmateAiVisibility(
      aiDisabled: widget.aiDisabled,
      child: OutlinedButton.icon(
        onPressed: () => _discussWithAi(
          _rewrite.text.trim().isNotEmpty ? _rewrite.text : _answer.text,
        ),
        icon: const Icon(Icons.chat_rounded, size: 20),
        label: Text(context.l10n.discussWithAi),
      ),
    ),
  ];

  List<Widget> _finishedStage(PracticeState state) => [
    Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border.all(color: context.colors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.check_circle_rounded,
            size: 40,
            color: context.colors.accent,
          ),
          const SizedBox(height: 20),
          Text(
            state.knewAnswer
                ? context.l10n.doneTitle
                : context.l10n.doneSubtitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n.progressSavedNote,
            style: TextStyle(color: context.colors.muted),
          ),
        ],
      ),
    ),
    const SizedBox(height: 20),
    FilledButton(
      onPressed: _next,
      child: Text(
        _cubit.hasNext ? context.l10n.nextQuestion : context.l10n.backToTopic,
      ),
    ),
  ];
}
