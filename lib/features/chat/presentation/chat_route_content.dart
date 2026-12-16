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
    : _scenario = _Free(chatId);

  const ChatRouteContent.createTopic({required this.createCubit, super.key})
    : _scenario = const _CreateTopic();

  ChatRouteContent.extendTopic({
    required this.createCubit,
    required InterviewTopic topic,
    super.key,
  }) : _scenario = _ExtendTopic(topic);

  ChatRouteContent.discussTopic({
    required this.createCubit,
    required InterviewTopic topic,
    super.key,
  }) : _scenario = _DiscussTopic(topic);

  ChatRouteContent.discussQuestion({
    required this.createCubit,
    required InterviewQuestion question,
    required int questionNumber,
    String draft = '',
    super.key,
  }) : _scenario = _DiscussQuestion(question, questionNumber, draft);

  ChatRouteContent.editQuestion({
    required this.createCubit,
    required InterviewTopic topic,
    required InterviewQuestion question,
    super.key,
  }) : _scenario = _EditQuestion(topic, question);

  final ChatCubit Function(ChatCubitParameters parameters) createCubit;
  final _ChatScenario _scenario;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final configuration = switch (_scenario) {
      _Free(:final chatId) => _Configuration(
        context: FreeConversationContext(chatId: chatId),
        title: l10n.freeChatTitle,
        systemPrompt: l10n.freeSystemPrompt,
        intro: l10n.freeChatIntro,
        suggestions: [
          l10n.freeSuggestionIcebreaker,
          l10n.freeSuggestionCareer,
          l10n.freeSuggestionFun,
        ],
      ),
      _CreateTopic() => _Configuration(
        context: const NewTopicCreationContext(),
        title: l10n.createChatTitle,
        systemPrompt: l10n.createSystemPrompt,
        intro: l10n.createChatIntro,
        suggestions: [
          l10n.createSuggestionDocker,
          l10n.createSuggestionTypescript,
          l10n.createSuggestionSql,
        ],
      ),
      _ExtendTopic(:final topic) => _Configuration(
        context: TopicExtensionContext(topicId: topic.id),
        title: l10n.appendChatTitle(topic.title),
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
      ),
      _DiscussTopic(:final topic) => _Configuration(
        context: const TopicDiscussionContext(),
        title: l10n.topicChatTitle(topic.title),
        systemPrompt: l10n.topicSystemPrompt(topic.title, topic.description),
        intro: l10n.topicChatIntro,
        suggestions: [
          l10n.topicSuggestionStart,
          l10n.topicSuggestionQuiz,
          l10n.topicSuggestionExplainer,
        ],
      ),
      _DiscussQuestion(:final question, :final questionNumber, :final draft) =>
        _Configuration(
          context: QuestionDiscussionContext(questionId: question.id),
          title: l10n.questionChatTitle(questionNumber),
          systemPrompt:
              l10n.questionSystemPrompt(question.prompt, question.answer) +
              (draft.trim().isNotEmpty
                  ? l10n.questionDraftPart(draft.trim())
                  : ''),
          intro: l10n.questionChatIntro,
          suggestions: const [],
          initialQuestion: question.prompt,
          initialInput: draft,
        ),
      _EditQuestion(:final topic, :final question) => _Configuration(
        context: QuestionEditingContext(questionId: question.id),
        title: l10n.appendChatTitle(topic.title),
        systemPrompt: l10n.questionSystemPrompt(
          question.prompt,
          question.answer,
        ),
        intro: l10n.questionChatIntro,
        suggestions: [l10n.appendSuggestionEdgeCases],
      ),
    };

    return BlocProvider(
      create: (_) => createCubit(
        ChatCubitParameters(
          context: configuration.context,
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

sealed class _ChatScenario {
  const _ChatScenario();
}

final class _Free extends _ChatScenario {
  const _Free(this.chatId);
  final String? chatId;
}

final class _CreateTopic extends _ChatScenario {
  const _CreateTopic();
}

final class _ExtendTopic extends _ChatScenario {
  const _ExtendTopic(this.topic);
  final InterviewTopic topic;
}

final class _DiscussTopic extends _ChatScenario {
  const _DiscussTopic(this.topic);
  final InterviewTopic topic;
}

final class _DiscussQuestion extends _ChatScenario {
  const _DiscussQuestion(this.question, this.questionNumber, this.draft);
  final InterviewQuestion question;
  final int questionNumber;
  final String draft;
}

final class _EditQuestion extends _ChatScenario {
  const _EditQuestion(this.topic, this.question);
  final InterviewTopic topic;
  final InterviewQuestion question;
}

class _Configuration {
  const _Configuration({
    required this.context,
    required this.title,
    required this.systemPrompt,
    required this.intro,
    required this.suggestions,
    this.initialQuestion,
    this.initialInput,
  });
  final ChatContext context;
  final String title;
  final String systemPrompt;
  final String intro;
  final List<String> suggestions;
  final String? initialQuestion;
  final String? initialInput;
}
