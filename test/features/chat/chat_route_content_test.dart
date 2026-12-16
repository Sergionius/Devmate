import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/chat/domain/entities/chat_context.dart';
import 'package:devmate/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:devmate/features/chat/presentation/screens/chat_screen.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';
import '../../support/test_app.dart';

// Empty history would open a new conversation instead of the requested ID.
class _SavedHistory extends ChatHistoryRepository {
  final chat = ChatSummary(
    id: 'history-id',
    title: 'Saved',
    updatedAt: DateTime.utc(2026),
  );

  @override
  Future<Result<List<ChatSummary>>> list() async => Success([chat]);

  @override
  Future<Result<ChatSummary?>> get(String id) async =>
      Success(id == chat.id ? chat : null);

  @override
  Future<Result<List<ChatMessage>>> loadMessages(String id) async =>
      const Success([ChatMessage(role: ChatMessageRole.user, text: 'Saved')]);
}

void main() {
  const question = InterviewQuestion(
    'q2',
    'What is DNS?',
    'Domain Name System',
  );
  final topic = InterviewTopic('t1', 'Networking', 'Internet basics', const [
    InterviewQuestion('q1', 'What is IP?', 'Internet Protocol'),
    question,
  ]);

  for (final locale in const [Locale('en'), Locale('ru')]) {
    void checkRoute(
      String path,
      void Function(AppLocalizations, ChatScreen, ChatCubit) verify, {
      String? draft,
    }) {
      testAppWidgets('$locale $path', (tester, harness) async {
        await harness.createApp(
          catalog: CatalogRepositoryImpl(baseTopics: [topic]),
          progressRepository: FakeProgressRepository(),
          chatHistoryRepository: _SavedHistory(),
          locale: locale,
        );
        await tester.pumpWidget(harness.app);
        harness.app.router.go(path, extra: draft);
        await tester.pumpAndSettle();

        final finder = find.byType(ChatScreen);
        final screen = tester.widget<ChatScreen>(finder);
        final context = tester.element(finder);
        expect(Localizations.localeOf(context), locale);
        expect(find.text(screen.title), findsOneWidget);
        expect(screen.initialInput, draft);
        expect(screen.initialQuestion, draft == null ? null : question.prompt);
        verify(AppLocalizations.of(context), screen, context.read<ChatCubit>());
      });
    }

    checkRoute('/chat/free/history-id', (l10n, screen, cubit) {
      expect(cubit.context, isA<FreeConversationContext>());
      expect(cubit.context.conversationId, 'history-id');
      expect(cubit.systemPrompt, l10n.freeSystemPrompt);
      expect(screen.title, l10n.freeChatTitle);
      expect(screen.intro, l10n.freeChatIntro);
      expect(screen.suggestions, [
        l10n.freeSuggestionIcebreaker,
        l10n.freeSuggestionCareer,
        l10n.freeSuggestionFun,
      ]);
    });

    checkRoute('/chat/create', (l10n, screen, cubit) {
      expect(cubit.context, isA<NewTopicCreationContext>());
      expect(cubit.context.extensionTopicId, isNull);
      expect(cubit.systemPrompt, l10n.createSystemPrompt);
      expect(screen.title, l10n.createChatTitle);
      expect(screen.intro, l10n.createChatIntro);
      expect(screen.suggestions, [
        l10n.createSuggestionDocker,
        l10n.createSuggestionTypescript,
        l10n.createSuggestionSql,
      ]);
    });

    checkRoute('/chat/create/t1', (l10n, screen, cubit) {
      expect(cubit.context, isA<TopicExtensionContext>());
      expect(cubit.context.extensionTopicId, topic.id);
      expect(
        cubit.systemPrompt,
        l10n.appendSystemPrompt(topic.title, '- What is IP?\n- What is DNS?'),
      );
      expect(screen.title, l10n.appendChatTitle(topic.title));
      expect(screen.intro, l10n.appendChatIntro);
      expect(screen.suggestions, [
        l10n.appendSuggestionBasics(topic.title),
        l10n.appendSuggestionPractice(topic.title),
        l10n.appendSuggestionEdgeCases,
      ]);
    });

    checkRoute('/chat/topic/t1', (l10n, screen, cubit) {
      expect(cubit.context, isA<TopicDiscussionContext>());
      expect(cubit.context.includesProgressTools, isFalse);
      expect(
        cubit.systemPrompt,
        l10n.topicSystemPrompt(topic.title, topic.description),
      );
      expect(screen.title, l10n.topicChatTitle(topic.title));
      expect(screen.intro, l10n.topicChatIntro);
      expect(screen.suggestions, [
        l10n.topicSuggestionStart,
        l10n.topicSuggestionQuiz,
        l10n.topicSuggestionExplainer,
      ]);
    });

    checkRoute('/chat/question/t1/1', (l10n, screen, cubit) {
      expect(cubit.context, isA<QuestionDiscussionContext>());
      expect(cubit.context.completableQuestionId, question.id);
      expect(cubit.context.editableQuestionId, question.id);
      expect(
        cubit.systemPrompt,
        l10n.questionSystemPrompt(question.prompt, question.answer) +
            l10n.questionDraftPart('My draft answer'),
      );
      expect(screen.title, l10n.questionChatTitle(2));
      expect(screen.intro, l10n.questionChatIntro);
      expect(screen.suggestions, isEmpty);
    }, draft: '  My draft answer  ');

    checkRoute('/topic/t1/edit/question/q2', (l10n, screen, cubit) {
      expect(cubit.context, isA<QuestionEditingContext>());
      expect(cubit.context.editableQuestionId, question.id);
      expect(cubit.context.completableQuestionId, isNull);
      expect(
        cubit.systemPrompt,
        l10n.questionSystemPrompt(question.prompt, question.answer),
      );
      expect(screen.title, l10n.appendChatTitle(topic.title));
      expect(screen.intro, l10n.questionChatIntro);
      expect(screen.suggestions, [l10n.appendSuggestionEdgeCases]);
    });
  }
}
