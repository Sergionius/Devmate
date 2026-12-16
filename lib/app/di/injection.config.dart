// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;

import '../../core/platform/app_environment.dart' as _i204;
import '../../features/ai_settings/data/repositories/llm_settings_repository.dart'
    as _i74;
import '../../features/ai_settings/domain/repositories/ai_settings_repository.dart'
    as _i304;
import '../../features/ai_settings/domain/repositories/connection_tester.dart'
    as _i1069;
import '../../features/ai_settings/presentation/cubit/ai_settings_cubit.dart'
    as _i508;
import '../../features/backup/data/repositories/backup_codec_impl.dart'
    as _i1061;
import '../../features/backup/data/repositories/backup_file_transfer_impl.dart'
    as _i207;
import '../../features/backup/domain/repositories/backup_codec.dart' as _i185;
import '../../features/backup/domain/repositories/backup_file_transfer.dart'
    as _i855;
import '../../features/backup/domain/repositories/backup_repository.dart'
    as _i979;
import '../../features/backup/presentation/cubit/backup_cubit.dart' as _i144;
import '../../features/catalog/data/datasources/user_topics_local_datasource.dart'
    as _i58;
import '../../features/catalog/data/repositories/catalog_codec_impl.dart'
    as _i479;
import '../../features/catalog/domain/entities/interview_topic.dart' as _i614;
import '../../features/catalog/domain/repositories/catalog_codec.dart' as _i673;
import '../../features/catalog/domain/repositories/catalog_editor.dart' as _i6;
import '../../features/catalog/domain/repositories/catalog_reader.dart'
    as _i971;
import '../../features/catalog/domain/repositories/catalog_repository.dart'
    as _i1018;
import '../../features/catalog/domain/repositories/catalog_transfer.dart'
    as _i44;
import '../../features/catalog/presentation/cubit/edit_topic_cubit.dart'
    as _i224;
import '../../features/chat/data/repositories/chat_reply_parser_impl.dart'
    as _i613;
import '../../features/chat/data/repositories/chat_session_factory_impl.dart'
    as _i617;
import '../../features/chat/domain/repositories/chat_reply_parser.dart'
    as _i1072;
import '../../features/chat/domain/repositories/chat_session_factory.dart'
    as _i1002;
import '../../features/chat/presentation/cubit/chat_cubit.dart' as _i305;
import '../../features/chat_history/data/repositories/chat_history_repository.dart'
    as _i123;
import '../../features/chat_history/domain/repositories/chat_history_access.dart'
    as _i274;
import '../../features/chat_history/presentation/cubit/chat_history_cubit.dart'
    as _i916;
import '../../features/home/presentation/cubit/home_cubit.dart' as _i9;
import '../../features/practice/presentation/cubit/practice_cubit.dart'
    as _i411;
import '../../features/search/presentation/cubit/search_cubit.dart' as _i341;
import '../../features/settings/data/datasources/preferences_local_datasource.dart'
    as _i480;
import '../../features/settings/data/repositories/preferences_repository_impl.dart'
    as _i121;
import '../../features/settings/domain/repositories/preferences_repository.dart'
    as _i45;
import '../../features/settings/presentation/cubit/settings_cubit.dart'
    as _i792;
import '../../features/training/data/datasources/progress_local_datasource.dart'
    as _i1043;
import '../../features/training/domain/repositories/progress_repository.dart'
    as _i135;
import '../../features/training/presentation/cubit/topic_cubit.dart' as _i582;
import '../../features/vacancy/domain/usecases/generate_vacancy_questions.dart'
    as _i36;
import '../../features/vacancy/presentation/cubit/vacancy_cubit.dart' as _i441;
import 'external_module.dart' as _i489;
import 'injection.dart' as _i464;

const String _prod = 'prod';

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final externalModule = _$ExternalModule();
    final appModule = _$AppModule();
    gh.lazySingleton<_i1069.ConnectionTester>(
      () => externalModule.connectionTester(),
    );
    gh.lazySingleton<_i480.PreferencesLocalDatasource>(
      () => _i480.PreferencesLocalDatasource(),
    );
    gh.lazySingleton<_i1043.ProgressLocalDatasource>(
      () => _i1043.LocalProgressDatasource(),
    );
    gh.lazySingleton<_i673.CatalogCodec>(() => const _i479.CatalogCodecImpl());
    gh.lazySingleton<_i855.BackupFileTransfer>(
      () => const _i207.BackupFileTransferImpl(),
    );
    gh.lazySingleton<_i58.UserTopicsDataSource>(
      () => _i58.LocalUserTopicsDataSource(),
    );
    gh.lazySingleton<_i304.AiSettingsRepository>(
      () =>
          _i74.LlmSettingsRepository(storage: gh<_i558.FlutterSecureStorage>()),
    );
    gh.lazySingleton<_i1002.ChatSessionFactory>(
      () => const _i617.ChatSessionFactoryImpl(),
    );
    gh.lazySingleton<_i1072.ChatReplyParser>(
      () => const _i613.ChatReplyParserImpl(),
    );
    gh.factory<_i508.AiSettingsCubit>(
      () => _i508.AiSettingsCubit(
        gh<_i304.AiSettingsRepository>(),
        gh<_i1069.ConnectionTester>(),
      ),
    );
    gh.factory<_i36.GenerateVacancyQuestions>(
      () => appModule.generateVacancyQuestions(gh<_i1072.ChatReplyParser>()),
    );
    gh.lazySingleton<_i185.BackupCodec>(
      () => _i1061.BackupCodecImpl(catalogCodec: gh<_i673.CatalogCodec>()),
    );
    gh.lazySingleton<_i45.PreferencesRepository>(
      () => _i121.PreferencesRepositoryImpl(
        gh<_i480.PreferencesLocalDatasource>(),
      ),
      dispose: (i) => i.dispose(),
    );
    gh.singleton<_i204.AppEnvironment>(
      () => externalModule.appEnvironment,
      registerFor: {_prod},
      dispose: _i489.disposeAppEnvironment,
    );
    gh.lazySingleton<_i489.CatalogLanguageSelection>(
      () => externalModule.catalogLanguageSelection,
      registerFor: {_prod},
    );
    gh.lazySingleton<_i558.FlutterSecureStorage>(
      () => externalModule.secureStorage,
      registerFor: {_prod},
    );
    gh.lazySingleton<_i123.ChatHistoryRepository>(
      () => externalModule.chatHistoryRepository,
      registerFor: {_prod},
      dispose: (i) => i.close(),
    );
    gh.lazySingleton<_i792.SettingsCubit>(
      () => _i792.SettingsCubit(gh<_i45.PreferencesRepository>()),
      dispose: _i792.disposeSettingsCubit,
    );
    gh.lazySingleton<_i274.ChatHistoryAccess>(
      () => externalModule.chatHistoryAccess(gh<_i123.ChatHistoryRepository>()),
    );
    gh.factory<_i916.ChatHistoryCubit>(
      () => _i916.ChatHistoryCubit(gh<_i274.ChatHistoryAccess>()),
    );
    gh.lazySingleton<_i1018.CatalogRepository>(
      () => externalModule.catalogRepository(
        gh<_i58.UserTopicsDataSource>(),
        gh<_i489.CatalogLanguageSelection>(),
      ),
      registerFor: {_prod},
      dispose: _i489.disposeCatalogRepository,
    );
    gh.lazySingleton<_i971.CatalogReader>(
      () => externalModule.catalogReader(gh<_i1018.CatalogRepository>()),
    );
    gh.lazySingleton<_i6.CatalogEditor>(
      () => externalModule.catalogEditor(gh<_i1018.CatalogRepository>()),
    );
    gh.lazySingleton<_i44.CatalogTransfer>(
      () => externalModule.catalogTransfer(gh<_i1018.CatalogRepository>()),
    );
    gh.factoryParam<_i224.EditTopicCubit, String, dynamic>(
      (topicId, _) => _i224.EditTopicCubit(
        gh<_i971.CatalogReader>(),
        gh<_i6.CatalogEditor>(),
        topicId,
      ),
    );
    gh.factory<_i341.SearchCubit>(
      () => _i341.SearchCubit(gh<_i971.CatalogReader>()),
    );
    gh.factory<_i441.VacancyCubit>(
      () => _i441.VacancyCubit(
        settings: gh<_i304.AiSettingsRepository>(),
        catalog: gh<_i971.CatalogReader>(),
        catalogEditor: gh<_i6.CatalogEditor>(),
        sessionFactory: gh<_i1002.ChatSessionFactory>(),
        generateQuestions: gh<_i36.GenerateVacancyQuestions>(),
      ),
    );
    gh.lazySingleton<_i135.ProgressRepository>(
      () => externalModule.progressRepository(
        gh<_i1043.ProgressLocalDatasource>(),
        gh<_i971.CatalogReader>(),
      ),
      registerFor: {_prod},
      dispose: _i489.disposeProgressRepository,
    );
    gh.lazySingleton<_i135.ProgressReader>(
      () => externalModule.progressReader(gh<_i135.ProgressRepository>()),
    );
    gh.lazySingleton<_i135.QuestionAnswerRecorder>(
      () => externalModule.answerRecorder(gh<_i135.ProgressRepository>()),
    );
    gh.lazySingleton<_i135.ProgressResetter>(
      () => externalModule.progressResetter(gh<_i135.ProgressRepository>()),
    );
    gh.lazySingleton<_i979.BackupRepository>(
      () => externalModule.backupRepository(
        gh<_i185.BackupCodec>(),
        gh<_i44.CatalogTransfer>(),
        gh<_i673.CatalogCodec>(),
        gh<_i135.ProgressRepository>(),
        gh<_i304.AiSettingsRepository>(),
        gh<_i45.PreferencesRepository>(),
        gh<_i274.ChatHistoryAccess>(),
      ),
    );
    gh.factoryParam<_i582.TopicCubit, String, dynamic>(
      (topicId, _) => _i582.TopicCubit(
        gh<_i971.CatalogReader>(),
        gh<_i135.ProgressReader>(),
        gh<_i135.ProgressResetter>(),
        topicId,
      ),
    );
    gh.factoryParam<_i411.PracticeCubit, _i614.InterviewTopic, int>(
      (topic, initialIndex) => _i411.PracticeCubit(
        topic,
        initialIndex,
        gh<_i135.ProgressReader>(),
        gh<_i135.QuestionAnswerRecorder>(),
      ),
    );
    gh.factoryParam<_i305.ChatCubit, _i305.ChatCubitParameters, dynamic>(
      (parameters, _) => _i305.ChatCubit(
        parameters,
        settingsRepository: gh<_i304.AiSettingsRepository>(),
        sessionFactory: gh<_i1002.ChatSessionFactory>(),
        catalog: gh<_i971.CatalogReader>(),
        catalogEditor: gh<_i6.CatalogEditor>(),
        progress: gh<_i135.ProgressReader>(),
        answerRecorder: gh<_i135.QuestionAnswerRecorder>(),
        historyRepository: gh<_i274.ChatHistoryAccess>(),
        replyParser: gh<_i1072.ChatReplyParser>(),
      ),
    );
    gh.factory<_i144.BackupCubit>(
      () => _i144.BackupCubit(
        gh<_i979.BackupRepository>(),
        gh<_i855.BackupFileTransfer>(),
      ),
    );
    gh.factory<_i9.HomeCubit>(
      () => _i9.HomeCubit(
        gh<_i971.CatalogReader>(),
        gh<_i6.CatalogEditor>(),
        gh<_i135.ProgressReader>(),
      ),
    );
    return this;
  }
}

class _$ExternalModule extends _i489.ExternalModule {}

class _$AppModule extends _i464.AppModule {}
