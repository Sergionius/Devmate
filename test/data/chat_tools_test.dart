import 'dart:convert';

import 'package:devmate/features/ai_settings/domain/entities/search_configuration.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/chat/data/datasources/chat_tools.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fake_progress_repository.dart';

void main() {
  final catalog = CatalogRepositoryImpl(
    baseTopics: [
      InterviewTopic('t1', 'Dart', 'Language', [
        const InterviewQuestion(
          'q1',
          'What is an isolate?',
          'A separate Dart memory heap.',
        ),
      ]),
    ],
  );

  test(
    'local tools read catalog and progress; proposals never write',
    () async {
      final tools = ChatTools(
        catalog: catalog,
        progress: FakeProgressRepository()..stored = {'q1': 5},
        allowedEditQuestionId: 'q1',
      );
      addTearDown(tools.dispose);
      expect(
        tools.definitions.map((tool) => tool.function.name),
        contains('get_questions'),
      );
      expect(
        tools.definitions.map((tool) => tool.function.name),
        isNot(contains('search_web')),
      );
      expect(
        jsonDecode(
          await tools.execute('find_questions', '{"query":"isolate"}'),
        ),
        hasLength(1),
      );
      expect(
        jsonDecode(
          await tools.execute('get_topic', '{"topic_id":"t1"}'),
        )['title'],
        'Dart',
      );
      expect(
        jsonDecode(
          await tools.execute('get_questions', '{"topic_id":"t1","offset":0}'),
        )['questions'],
        hasLength(1),
      );
      expect(
        jsonDecode(await tools.execute('get_progress', '{}'))[0]['reviewed'],
        1,
      );
      expect(
        jsonDecode(
          await tools.execute(
            'propose_questions',
            '{"topic":"Dart","questions":[{"prompt":"New question","answer":"New answer"}]}',
          ),
        )['status'],
        'pending_user_confirmation',
      );
      expect(tools.proposedDraft?.questions.single.$1, 'New question');
      expect(
        jsonDecode(
          await tools.execute(
            'propose_answer_edit',
            '{"question_id":"q1","answer":"New"}',
          ),
        )['status'],
        'pending_user_confirmation',
      );
      expect(tools.proposedAnswerUpdate?.answer, 'New');
      tools.resetProposals();
      expect(tools.proposedDraft, isNull);
      expect(tools.proposedAnswerUpdate, isNull);
      expect(
        catalog.topicById('t1')!.questions.single.answer,
        'A separate Dart memory heap.',
      );
      expect(
        jsonDecode(
          await tools.execute('fetch_page', '{"url":"https://example.com"}'),
        )['error'],
        isNotNull,
      );
    },
  );

  test('progress tool is omitted when progress is unavailable', () async {
    final tools = ChatTools(catalog: catalog);
    addTearDown(tools.dispose);
    expect(
      tools.definitions.map((tool) => tool.function.name),
      isNot(contains('get_progress')),
    );
    final result = jsonDecode(await tools.execute('get_progress', '{}'));
    expect(result['error'], isNotNull);
  });

  test(
    'get_progress deliberately rereads storage after initialization',
    () async {
      final progress = FakeProgressRepository()..stored = {'q1': 5};
      final tools = ChatTools(
        catalog: catalog,
        progress: progress,
        allowedEditQuestionId: 'q1',
      );
      addTearDown(tools.dispose);
      await progress.ensureInitialized();
      expect(progress.loadCalls, 1);

      // The AI progress query keeps its deliberate fresh read: scores
      // persisted after initialization are observed on the next call.
      progress.stored = {'q1': 10};
      final scores =
          jsonDecode(await tools.execute('get_progress', '{}')) as List;
      expect(scores.single['completed'], 1);
      expect(scores.single['reviewed'], 0);
      expect(progress.loadCalls, 2);
    },
  );

  test('completion tool is scoped to the current practice question', () async {
    final progress = FakeProgressRepository();
    await progress.load();
    final otherChat = ChatTools(catalog: catalog);
    final tools = ChatTools(
      catalog: catalog,
      allowedCompleteQuestionId: 'q1',
      answerRecorder: progress,
    );
    addTearDown(otherChat.dispose);
    addTearDown(tools.dispose);
    expect(
      otherChat.definitions.map((t) => t.function.name),
      isNot(contains('complete_current_question')),
    );
    expect(
      tools.definitions.map((t) => t.function.name),
      contains('complete_current_question'),
    );
    final result = jsonDecode(
      await tools.execute('complete_current_question', '{}'),
    );
    expect(result['status'], 'completed');
    expect(result['question_id'], 'q1');
    expect(progress.stored['q1'], 10);
    final denied = ChatTools(
      catalog: catalog,
      allowedCompleteQuestionId: 'unknown',
      answerRecorder: progress,
    );
    addTearDown(denied.dispose);
    expect(
      jsonDecode(
        await denied.execute('complete_current_question', '{}'),
      )['error'],
      isNotNull,
    );
    expect(progress.stored['q1'], 10);
  });

  test(
    'completion tool reports failed persistence without claiming success',
    () async {
      final progress = FakeProgressRepository(failSave: true);
      await progress.load();
      final tools = ChatTools(
        catalog: catalog,
        allowedCompleteQuestionId: 'q1',
        answerRecorder: progress,
      );
      addTearDown(tools.dispose);
      final result = jsonDecode(
        await tools.execute('complete_current_question', '{}'),
      );
      expect(result['error'], isNotNull);
      expect(result['status'], isNull);
    },
  );

  test(
    'Exa search authenticates, returns URLs, and only fetches found URLs',
    () async {
      final requests = <String>[];
      final client = MockClient((request) async {
        requests.add(request.url.path);
        expect(request.url.host, 'api.exa.ai');
        expect(request.headers['Authorization'], 'Bearer sample-key');
        if (request.url.path == '/search') {
          expect(jsonDecode(request.body)['type'], 'auto');
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'title': 'Flutter docs',
                  'url': 'https://docs.flutter.dev/',
                  'highlights': ['Official guide'],
                },
              ],
            }),
            200,
          );
        }
        expect(jsonDecode(request.body)['urls'], ['https://docs.flutter.dev/']);
        return http.Response(
          jsonEncode({
            'results': [
              {
                'title': 'Flutter docs',
                'url': 'https://docs.flutter.dev/',
                'text': 'Official documentation',
              },
            ],
          }),
          200,
        );
      });
      final tools = ChatTools(
        searchConfiguration: const SearchConfiguration(exaKey: 'sample-key'),
        client: client,
      );
      addTearDown(client.close);
      expect(
        jsonDecode(
          await tools.execute('fetch_page', '{"url":"https://other.example/"}'),
        )['error'],
        isNotNull,
      );
      expect(
        jsonDecode(
          await tools.execute('search_web', '{"query":"Flutter"}'),
        )[0]['url'],
        'https://docs.flutter.dev/',
      );
      expect(
        jsonDecode(
          await tools.execute(
            'fetch_page',
            '{"url":"https://docs.flutter.dev/"}',
          ),
        )[0]['text'],
        'Official documentation',
      );
      expect(requests, ['/search', '/contents']);
    },
  );

  test('Brave searches with its key and normalizes results', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.search.brave.com');
      expect(request.url.queryParameters['q'], 'Dart isolates');
      expect(request.headers['X-Subscription-Token'], 'brave-key');
      return http.Response(
        jsonEncode({
          'web': {
            'results': [
              {
                'title': 'Dart',
                'url': 'https://dart.dev/',
                'description': 'Language docs',
              },
            ],
          },
        }),
        200,
      );
    });
    final tools = ChatTools(
      searchConfiguration: const SearchConfiguration(
        provider: SearchProvider.brave,
        braveKey: 'brave-key',
      ),
      client: client,
    );
    addTearDown(client.close);
    expect(
      tools.definitions.map((t) => t.function.name),
      contains('search_web'),
    );
    expect(
      tools.definitions.map((t) => t.function.name),
      isNot(contains('fetch_page')),
    );
    final result = jsonDecode(
      await tools.execute('search_web', '{"query":"Dart isolates"}'),
    );
    expect(result[0]['url'], 'https://dart.dev/');
  });

  test('Tavily searches with its key and normalizes results', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.tavily.com');
      expect(request.headers['Authorization'], 'Bearer tavily-key');
      expect(jsonDecode(request.body)['query'], 'Dart official documentation');
      return http.Response(
        jsonEncode({
          'results': [
            {
              'title': 'Docs',
              'url': 'https://dart.dev/',
              'content': 'Dart docs',
            },
          ],
        }),
        200,
      );
    });
    final tools = ChatTools(
      searchConfiguration: const SearchConfiguration(
        provider: SearchProvider.tavily,
        tavilyKey: 'tavily-key',
      ),
      client: client,
    );
    addTearDown(client.close);
    final result = jsonDecode(
      await tools.execute('get_documentation', '{"query":"Dart"}'),
    );
    expect(result[0]['text'], 'Dart docs');
  });

  test('Exa failures do not leak credentials into tool output', () async {
    final client = MockClient(
      (_) async => http.Response('invalid secret', 401),
    );
    final tools = ChatTools(
      searchConfiguration: const SearchConfiguration(exaKey: 'private-key'),
      client: client,
    );
    addTearDown(client.close);
    final messages = <String>[];
    final previous = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) messages.add(message);
    };
    late final String result;
    try {
      result = await tools.execute('search_web', '{"query":"Flutter"}');
    } finally {
      debugPrint = previous;
    }
    expect(result, contains('HTTP 401'));
    expect(messages.join(' '), contains('Exa /search: HTTP 401'));
    expect('${messages.join(' ')} $result', isNot(contains('private-key')));
    expect('${messages.join(' ')} $result', isNot(contains('invalid secret')));
  });
}
