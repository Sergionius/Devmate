// ignore_for_file: prefer_initializing_formals, prefer_const_constructors_in_immutables

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../../catalog/domain/entities/interview_question.dart';
import '../../catalog/domain/entities/interview_topic.dart';
import '../domain/entities/chat_context.dart';
import 'cubit/chat_cubit.dart';
import 'screens/chat_screen.dart';

/// Builds the localized content and Cubit for a chat route scenario.
class ChatRouteContent extends StatelessWidget {
  ChatRouteContent.free({required this.createCubit, String? chatId, super.key})
    : _kind = _ChatRouteKind.free,
      chatContext = FreeConversationContext(chatId: chatId),
      questionNumber = 0,
      _topic = null,
      _question = null,
      draft = null;

  const ChatRouteContent.createTopic({required this.createCubit, super.key})
    : _kind = _ChatRouteKind.createTopic,
      chatContext = const NewTopicCreationContext(),
      questionNumber = 0,
      _topic = null,
      _question = null,
      draft = null;

  ChatRouteContent.extendTopic({
    required this.createCubit,
    required InterviewTopic topic,
    super.key,
  }) : _kind = _ChatRouteKind.extendTopic,
       chatContext = TopicExtensionContext(topicId: topic.id),
       questionNumber = 0,
       _topic = topic,
       _question = null,
       draft = null;

  const ChatRouteContent.discussTopic({
    required this.createCubit,
    required InterviewTopic topic,
    super.key,
  }) : _kind = _ChatRouteKind.discussTopic,
       chatContext = const TopicDiscussionContext(),
       questionNumber = 0,
       _topic = topic,
       _question = null,
       draft = null;

  ChatRouteContent.discussQuestion({
    required this.createCubit,
    required InterviewQuestion question,
    required this.questionNumber,
    this.draft = '',
    super.key,
  }) : _kind = _ChatRouteKind.discussQuestion,
       chatContext = QuestionDiscussionContext(questionId: question.id),
       _topic = null,
       _question = question;

  ChatRouteContent.editQuestion({
    required this.createCubit,
    required InterviewTopic topic,
    required InterviewQuestion question,
    super.key,
  }) : _kind = _ChatRouteKind.editQuestion,
       chatContext = QuestionEditingContext(questionId: question.id),
       questionNumber = 0,
       _topic = topic,
       _question = question,
       draft = null;

  final ChatCubit Function(ChatCubitParameters parameters) createCubit;
  final ChatContext chatContext;
  final _ChatRouteKind _kind;
  final int questionNumber;
  final InterviewTopic? _topic;
  final InterviewQuestion? _question;
  final String? draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final topic = _topic;
    final question = _question;
    final draftText = draft ?? '';
    final configuration = switch (_kind) {
      _ChatRouteKind.free => (
        title: l10n.freeChatTitle,
        systemPrompt: l10n.freeSystemPrompt,
        intro: l10n.freeChatIntro,
        suggestions: [
          l10n.freeSuggestionIcebreaker,
          l10n.freeSuggestionCareer,
          l10n.freeSuggestionFun,
        ],
        initialQuestion: null,
        initialInput: null,
      ),
      _ChatRouteKind.createTopic => (
        title: l10n.createChatTitle,
        systemPrompt: l10n.createSystemPrompt,
        intro: l10n.createChatIntro,
        suggestions: [
          l10n.createSuggestionDocker,
          l10n.createSuggestionTypescript,
          l10n.createSuggestionSql,
        ],
        initialQuestion: null,
        initialInput: null,
      ),
      _ChatRouteKind.extendTopic => (
        title: l10n.appendChatTitle(topic!.title),
        systemPrompt: l10n.appendSystemPrompt(
          topic.title,
          topic.questions.map((item) => '- ${item.prompt}').join('\n'),
        ),
        intro: l10n.appendChatIntro,
        suggestions: [
          l10n.appendSuggestionBasics(topic.title),
          l10n.appendSuggestionPractice(topic.title),
          l10n.appendSuggestionEdgeCases,
        ],
        initialQuestion: null,
        initialInput: null,
      ),
      _ChatRouteKind.discussTopic => (
        title: l10n.topicChatTitle(topic!.title),
        systemPrompt: l10n.topicSystemPrompt(topic.title, topic.description),
        intro: l10n.topicChatIntro,
        suggestions: [
          l10n.topicSuggestionStart,
          l10n.topicSuggestionQuiz,
          l10n.topicSuggestionExplainer,
        ],
        initialQuestion: null,
        initialInput: null,
      ),
      _ChatRouteKind.discussQuestion => (
        title: l10n.questionChatTitle(questionNumber),
        systemPrompt:
            l10n.questionSystemPrompt(question!.prompt, question.answer) +
            (draftText.trim().isNotEmpty
                ? l10n.questionDraftPart(draftText.trim())
                : ''),
        intro: l10n.questionChatIntro,
        suggestions: const <String>[],
        initialQuestion: question.prompt,
        initialInput: draftText,
      ),
      _ChatRouteKind.editQuestion => (
        title: l10n.appendChatTitle(topic!.title),
        systemPrompt: l10n.questionSystemPrompt(
          question!.prompt,
          question.answer,
        ),
        intro: l10n.questionChatIntro,
        suggestions: [l10n.appendSuggestionEdgeCases],
        initialQuestion: null,
        initialInput: null,
      ),
    };

    return BlocProvider(
      create: (_) => createCubit(
        ChatCubitParameters(
          context: chatContext,
          systemPrompt: configuration.systemPrompt,
        ),
      )..loadSettings(),
      child: ChatScreen(
        title: configuration.title,
        intro: configuration.intro,
        suggestions: configuration.suggestions,
        initialQuestion: configuration.initialQuestion,
        initialInput: configuration.initialInput,
      ),
    );
  }
}

enum _ChatRouteKind {
  free,
  createTopic,
  extendTopic,
  discussTopic,
  discussQuestion,
  editQuestion,
}
