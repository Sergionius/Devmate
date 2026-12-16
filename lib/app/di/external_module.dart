import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

import '../../core/platform/app_environment.dart';
import '../../features/ai_settings/data/datasources/secure_storage_factory.dart';
import '../../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../features/ai_settings/domain/repositories/connection_tester.dart';
import '../../features/backup/domain/repositories/backup_codec.dart';
import '../../features/backup/domain/repositories/backup_repository.dart';
import '../../features/backup/domain/usecases/backup_coordinator.dart';
import '../../features/catalog/data/datasources/user_topics_local_datasource.dart';
import '../../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../../features/catalog/domain/entities/interview_topic.dart';
import '../../features/catalog/domain/repositories/catalog_codec.dart';
import '../../features/catalog/domain/repositories/catalog_editor.dart';
import '../../features/catalog/domain/repositories/catalog_reader.dart';
import '../../features/catalog/domain/repositories/catalog_repository.dart';
import '../../features/catalog/domain/repositories/catalog_transfer.dart';
import '../../features/chat/data/repositories/connection_tester_impl.dart';
import '../../features/chat_history/data/repositories/chat_history_repository.dart';
import '../../features/chat_history/domain/repositories/chat_history_access.dart';
import '../../features/settings/domain/repositories/preferences_repository.dart';
import '../../features/training/data/datasources/progress_local_datasource.dart';
import '../../features/training/data/repositories/progress_repository_impl.dart';
import '../../features/training/domain/repositories/progress_repository.dart';

void disposeAppEnvironment(AppEnvironment environment) => environment.dispose();

/// Disposes the authoritative catalog repository when the owning container
/// resets. Registered exactly once against the aggregate registration, so
/// narrow capability aliases add no disposal of their own.
Future<void> disposeCatalogRepository(CatalogRepository repository) async {
  if (repository is CatalogRepositoryImpl) await repository.dispose();
}

/// Disposes the authoritative progress repository when the owning container
/// resets. Registered exactly once against the aggregate registration, so
/// narrow capability aliases add no disposal of their own.
Future<void> disposeProgressRepository(ProgressRepository repository) async {
  if (repository is ProgressRepositoryImpl) await repository.dispose();
}

/// Application-owned runtime configuration for composition values that are
/// only known after startup work; Injectable cannot construct the saved
/// catalog language. Bootstrap assigns [baseTopics] after preferences load
/// and before the lazy generated catalog registration is first resolved, so
/// the generated configuration never eagerly constructs the catalog. Flutter
/// locale resolution stays in application composition; Domain never sees it.
class CatalogLanguageSelection {
  /// Built-in topics for the selected catalog language; `null` until
  /// bootstrap assigns it, in which case the repository's own default
  /// language applies.
  List<InterviewTopic>? baseTopics;
}

/// Providers for platform-owned dependencies and runtime composition that
/// Injectable cannot construct from application-owned implementation
/// annotations alone.
@module
abstract class ExternalModule {
  /// Application-owned runtime selection of the built-in catalog language;
  /// bootstrap assigns it after saved preferences are loaded.
  @Environment(Environment.prod)
  @lazySingleton
  CatalogLanguageSelection get catalogLanguageSelection =>
      CatalogLanguageSelection();

  /// Authoritative catalog repository, registered against its aggregate
  /// Domain interface. Production-only: test containers register explicit
  /// test instances. Lazy so the catalog is constructed only when first
  /// resolved — after bootstrap has assigned the saved catalog language.
  @Environment(Environment.prod)
  @LazySingleton(dispose: disposeCatalogRepository)
  CatalogRepository catalogRepository(
    UserTopicsDataSource userTopics,
    CatalogLanguageSelection catalogLanguage,
  ) => CatalogRepositoryImpl(
    userTopicsRepository: userTopics,
    baseTopics: catalogLanguage.baseTopics,
  );

  /// Authoritative progress repository, sharing the same authoritative
  /// [CatalogReader] alias the rest of the application resolves.
  @Environment(Environment.prod)
  @LazySingleton(dispose: disposeProgressRepository)
  ProgressRepository progressRepository(
    ProgressLocalDatasource progressDatasource,
    CatalogReader catalog,
  ) => ProgressRepositoryImpl(
    localDatasource: progressDatasource,
    catalogRepository: catalog,
  );
  @lazySingleton
  ConnectionTester connectionTester() => const ConnectionTesterImpl();

  @lazySingleton
  CatalogReader catalogReader(CatalogRepository repository) => repository;

  @lazySingleton
  ProgressReader progressReader(ProgressRepository repository) => repository;

  @lazySingleton
  QuestionAnswerRecorder answerRecorder(ProgressRepository repository) =>
      repository;

  @lazySingleton
  ProgressResetter progressResetter(ProgressRepository repository) =>
      repository;

  @lazySingleton
  CatalogEditor catalogEditor(CatalogRepository repository) => repository;

  @lazySingleton
  CatalogTransfer catalogTransfer(CatalogRepository repository) => repository;

  /// One host adapter for the lifetime of the app. It owns host listeners and
  /// is disposed only when the application container is reset.
  @Environment(Environment.prod)
  @Singleton(dispose: disposeAppEnvironment)
  AppEnvironment get appEnvironment => createAppEnvironment();

  /// Use the file-based macOS Keychain so API-key storage does not require
  /// Keychain Sharing entitlements.
  @Environment(Environment.prod)
  @lazySingleton
  FlutterSecureStorage get secureStorage => createSecureStorage();

  /// Database construction uses a conditional platform factory and is kept in
  /// the existing persistence adapter, but the repository lifetime is owned
  /// by the application container.
  @Environment(Environment.prod)
  @lazySingleton
  ChatHistoryRepository get chatHistoryRepository => ChatHistoryRepository();

  @lazySingleton
  ChatHistoryAccess chatHistoryAccess(ChatHistoryRepository repository) =>
      repository;

  /// Backup orchestration is a pure Domain use case but depends on runtime
  /// catalog and progress instances, so its composition belongs here.
  @lazySingleton
  BackupRepository backupRepository(
    BackupCodec codec,
    CatalogTransfer catalog,
    CatalogCodec catalogCodec,
    ProgressRepository progress,
    AiSettingsRepository aiSettings,
    PreferencesRepository preferences,
    ChatHistoryAccess chatHistory,
  ) => BackupCoordinator(
    codec: codec,
    catalog: catalog,
    catalogCodec: catalogCodec,
    progress: progress,
    aiSettings: aiSettings,
    preferences: preferences,
    chatHistory: chatHistory,
  );
}
