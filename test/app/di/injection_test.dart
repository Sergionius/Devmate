import 'package:devmate/app/di/external_module.dart';
import 'package:devmate/app/di/injection.dart';
import 'package:devmate/app/startup/startup_cubit.dart';
import 'package:devmate/app/startup/startup_state.dart';
import 'package:devmate/core/platform/app_environment.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/repositories/connection_tester.dart';
import 'package:devmate/features/backup/data/repositories/backup_codec_impl.dart';
import 'package:devmate/features/backup/data/repositories/backup_file_transfer_impl.dart';
import 'package:devmate/features/backup/domain/repositories/backup_codec.dart';
import 'package:devmate/features/backup/domain/repositories/backup_file_transfer.dart';
import 'package:devmate/features/backup/domain/repositories/backup_repository.dart';
import 'package:devmate/features/backup/domain/usecases/backup_coordinator.dart';
import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_editor.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_reader.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_transfer.dart';
import 'package:devmate/features/catalog/presentation/cubit/edit_topic_cubit.dart';
import 'package:devmate/features/chat/data/repositories/chat_reply_parser_impl.dart';
import 'package:devmate/features/chat/data/repositories/chat_session_factory_impl.dart';
import 'package:devmate/features/chat/data/repositories/connection_tester_impl.dart';
import 'package:devmate/features/chat/domain/repositories/chat_reply_parser.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session_factory.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:devmate/features/home/presentation/cubit/home_cubit.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_cubit.dart';
import 'package:devmate/features/search/presentation/cubit/search_cubit.dart';
import 'package:devmate/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/training/data/datasources/progress_local_datasource.dart';
import 'package:devmate/features/training/data/repositories/progress_repository_impl.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:devmate/features/training/presentation/cubit/topic_cubit.dart';
import 'package:devmate/features/vacancy/presentation/cubit/vacancy_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart' hide test;

import '../../support/test_dependencies.dart';

void main() {
  test(
    'default application configuration registers production services',
    () async {
      final container = GetIt.asNewInstance();
      await configureDependencies(container: container);
      expect(container.isRegistered<AppEnvironment>(), isTrue);
      expect(container.isRegistered<CatalogLanguageSelection>(), isTrue);
      expect(container.isRegistered<CatalogRepository>(), isTrue);
      expect(container.isRegistered<ProgressRepository>(), isTrue);
      await container.reset();
    },
  );

  test(
    'generated production registrations defer construction and own disposal',
    () async {
      final container = GetIt.asNewInstance();
      await configureDependencies(container: container);

      // Lazy registration: a language assigned only after configuration is
      // the one the catalog is built with, proving construction was deferred
      // past configureDependencies (saved settings load between the two).
      final selection = container<CatalogLanguageSelection>();
      expect(selection.baseTopics, isNull);
      selection.baseTopics = [
        InterviewTopic('runtime-topic', 'Runtime', '', const [
          InterviewQuestion('runtime-question', 'Question?', 'Answer.'),
        ]),
      ];
      final catalog = container<CatalogRepository>();
      expect(catalog, isA<CatalogRepositoryImpl>());
      expect(
        catalog.topics.map((topic) => topic.id),
        contains('runtime-topic'),
      );
      final progress = container<ProgressRepository>();
      expect(progress, isA<ProgressRepositoryImpl>());

      // Every capability alias forwards the same authoritative instances.
      expect(identical(container<CatalogReader>(), catalog), isTrue);
      expect(identical(container<CatalogEditor>(), catalog), isTrue);
      expect(identical(container<CatalogTransfer>(), catalog), isTrue);
      expect(identical(container<ProgressReader>(), progress), isTrue);
      expect(identical(container<QuestionAnswerRecorder>(), progress), isTrue);
      expect(identical(container<ProgressResetter>(), progress), isTrue);

      // Disposal is registered once against the owning aggregate
      // registration: resetting the container disposes both repositories.
      await container.reset();
      await expectLater(
        (catalog as CatalogRepositoryImpl).createTopic('title', '', const []),
        throwsStateError,
      );
      expect(
        (await (progress as ProgressRepositoryImpl).resetProgress()).isFailure,
        isTrue,
      );
    },
  );

  test(
    'test environment keeps repository registrations separate from production',
    () async {
      final container = GetIt.asNewInstance();
      await configureDependencies(
        container: container,
        environment: Environment.test,
      );

      // Production repositories are not generated into the test environment;
      // createTestDependencies registers explicit test instances instead.
      expect(container.isRegistered<CatalogRepository>(), isFalse);
      expect(container.isRegistered<ProgressRepository>(), isFalse);
      expect(container.isRegistered<CatalogLanguageSelection>(), isFalse);
      await container.reset();
    },
  );

  test(
    'isolated test container resolves generated domain registrations',
    () async {
      final catalog = CatalogRepositoryImpl(baseTopics: const []);
      final dependencies = await createTestDependencies(catalog: catalog);
      addTearDown(() => disposeTestDependencies(dependencies));

      expect(
        dependencies<AiSettingsRepository>(),
        isA<LlmSettingsRepository>(),
      );
      expect(dependencies<ConnectionTester>(), isA<ConnectionTesterImpl>());
      expect(dependencies<BackupCodec>(), isA<BackupCodecImpl>());
      expect(dependencies<BackupFileTransfer>(), isA<BackupFileTransferImpl>());
      expect(dependencies.isRegistered<BackupRepository>(), isTrue);
      expect(dependencies<BackupRepository>(), isA<BackupCoordinator>());
      expect(dependencies<ChatReplyParser>(), isA<ChatReplyParserImpl>());
      expect(dependencies<ChatSessionFactory>(), isA<ChatSessionFactoryImpl>());
      expect(dependencies<ChatHistoryAccess>(), isA<ChatHistoryRepository>());
      expect(
        dependencies<PreferencesRepository>(),
        isA<PreferencesRepositoryImpl>(),
      );
      expect(
        dependencies<UserTopicsDataSource>(),
        isA<LocalUserTopicsDataSource>(),
      );
      expect(
        dependencies<ProgressLocalDatasource>(),
        isA<LocalProgressDatasource>(),
      );

      // Runtime language selects this catalog instance, and progress must use
      // that exact instance rather than constructing a second repository.
      expect(identical(dependencies<CatalogRepository>(), catalog), isTrue);
      expect(identical(dependencies<CatalogReader>(), catalog), isTrue);
      expect(identical(dependencies<CatalogEditor>(), catalog), isTrue);
      expect(identical(dependencies<CatalogTransfer>(), catalog), isTrue);
      expect(dependencies.isRegistered<ProgressRepository>(), isTrue);
      expect(
        identical(
          dependencies<ProgressReader>(),
          dependencies<ProgressRepository>(),
        ),
        isTrue,
      );
      expect(
        identical(
          dependencies<QuestionAnswerRecorder>(),
          dependencies<ProgressRepository>(),
        ),
        isTrue,
      );
      expect(
        identical(
          dependencies<ProgressResetter>(),
          dependencies<ProgressRepository>(),
        ),
        isTrue,
      );

      final topic = (await catalog.createTopic(
        'Docker',
        '',
        const [],
      )).valueOrNull!;
      final editor = dependencies<EditTopicCubit>(param1: topic.id);
      expect(editor.state.topic?.id, topic.id);
      await editor.close();
      final home = dependencies<HomeCubit>();
      // Route-scoped Cubit resolutions stay independent while sharing the
      // authoritative repositories through the capability aliases above.
      final homeDuplicate = dependencies<HomeCubit>();
      expect(identical(home, homeDuplicate), isFalse);
      await home.close();
      await homeDuplicate.close();
      final topicCubit = dependencies<TopicCubit>(param1: topic.id);
      expect(topicCubit.state.topic?.id, topic.id);
      await topicCubit.close();

      final practiceTopic = InterviewTopic('practice', 'Practice', '', [
        const InterviewQuestion('q', 'Question?', 'Answer.'),
      ]);
      final practice = dependencies<PracticeCubit>(
        param1: practiceTopic,
        param2: 0,
      );
      expect(practice.topic.id, practiceTopic.id);
      final practiceDuplicate = dependencies<PracticeCubit>(
        param1: practiceTopic,
        param2: 1,
      );
      expect(identical(practice, practiceDuplicate), isFalse);
      await practice.close();
      await practiceDuplicate.close();

      final searchOne = dependencies<SearchCubit>();
      final searchTwo = dependencies<SearchCubit>();
      expect(identical(searchOne, searchTwo), isFalse);
      await searchOne.close();
      await searchTwo.close();

      final vacancy = dependencies<VacancyCubit>();
      await vacancy.close();
    },
  );

  test(
    'disposing repositories rejects mutations before closing streams',
    () async {
      final catalog = CatalogRepositoryImpl(baseTopics: const []);
      final catalogDisposal = catalog.dispose();
      await expectLater(
        catalog.createTopic('title', 'description', const []),
        throwsStateError,
      );
      await catalogDisposal;

      final progress = ProgressRepositoryImpl(
        localDatasource: LocalProgressDatasource(),
      );
      final progressDisposal = progress.dispose();
      expect((await progress.resetProgress()).isFailure, isTrue);
      await progressDisposal;
    },
  );

  test('the test container owns the startup cubit and disposes its router on reset', () async {
    final catalog = CatalogRepositoryImpl(baseTopics: const []);
    final dependencies = await createTestDependencies(catalog: catalog);
    final startup = dependencies<StartupCubit>();
    await startup.initialize();
    final ready = startup.state;
    expect(ready, isA<StartupReady>());

    await disposeTestDependencies(dependencies);
    expect(startup.isClosed, isTrue);
  });

  test(
    'separate test containers have independent singleton registrations',
    () async {
      final firstCatalog = CatalogRepositoryImpl(baseTopics: const []);
      final secondCatalog = CatalogRepositoryImpl(baseTopics: const []);
      final first = await createTestDependencies(catalog: firstCatalog);
      final second = await createTestDependencies(catalog: secondCatalog);
      addTearDown(() async {
        await disposeTestDependencies(first);
        await disposeTestDependencies(second);
      });

      expect(identical(first, second), isFalse);
      expect(identical(first<CatalogRepository>(), firstCatalog), isTrue);
      expect(identical(second<CatalogRepository>(), secondCatalog), isTrue);
      expect(identical(first<CatalogReader>(), firstCatalog), isTrue);
      expect(identical(first<CatalogEditor>(), firstCatalog), isTrue);
      expect(identical(first<CatalogTransfer>(), firstCatalog), isTrue);
      expect(
        identical(
          first<PreferencesRepository>(),
          second<PreferencesRepository>(),
        ),
        isFalse,
      );
    },
  );
}
