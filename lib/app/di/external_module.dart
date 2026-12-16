import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

import '../../core/platform/app_environment.dart';
import '../../features/ai_settings/data/datasources/secure_storage_factory.dart';
import '../../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../features/ai_settings/domain/repositories/connection_tester.dart';
import '../../features/backup/domain/repositories/backup_codec.dart';
import '../../features/backup/domain/repositories/backup_repository.dart';
import '../../features/backup/domain/usecases/backup_coordinator.dart';
import '../../features/catalog/domain/repositories/catalog_codec.dart';
import '../../features/catalog/domain/repositories/catalog_editor.dart';
import '../../features/catalog/domain/repositories/catalog_reader.dart';
import '../../features/catalog/domain/repositories/catalog_repository.dart';
import '../../features/catalog/domain/repositories/catalog_transfer.dart';
import '../../features/chat/data/repositories/connection_tester_impl.dart';
import '../../features/chat_history/data/repositories/chat_history_repository.dart';
import '../../features/chat_history/domain/repositories/chat_history_access.dart';
import '../../features/settings/domain/repositories/preferences_repository.dart';
import '../../features/training/domain/repositories/progress_repository.dart';

void disposeAppEnvironment(AppEnvironment environment) => environment.dispose();

/// Providers for platform-owned dependencies that Injectable cannot construct
/// from application-owned implementation annotations.
@module
abstract class ExternalModule {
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
