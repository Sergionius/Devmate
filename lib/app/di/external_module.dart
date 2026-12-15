import 'package:get_it/get_it.dart';

import '../../core/platform/app_environment.dart';
import '../../features/ai_settings/data/repositories/connection_tester_impl.dart';
import '../../features/ai_settings/data/repositories/llm_settings_repository.dart';
import '../../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../features/ai_settings/domain/repositories/connection_tester.dart';
import '../../features/backup/data/repositories/backup_codec_impl.dart';
import '../../features/backup/domain/repositories/backup_codec.dart';
import '../../features/chat/data/repositories/chat_reply_parser_impl.dart';
import '../../features/chat/data/repositories/chat_session_factory_impl.dart';
import '../../features/chat/domain/repositories/chat_reply_parser.dart';
import '../../features/chat/domain/repositories/chat_session_factory.dart';

/// Registers dependencies that injectable cannot generate:
///
/// - platform-channel backed services and conditional IO/web implementations,
/// - third-party clients that require manual construction or configuration,
/// - instances owned by the host platform (e.g. the Telegram bridge).
///
/// Called by `configureDependencies` before the generated initializer runs,
/// so generated factories can depend on anything registered here. The
/// [environment] parameter mirrors the injectable environment and allows
/// environment-specific overrides, which keeps test configurations isolated
/// from production registrations.
///
/// `configureDependencies` must run at most once per container lifetime:
/// bootstrap calls it once for the application, and tests reset the container
/// with `getIt.reset()` before re-registering their own fakes.
void registerExternalDependencies(GetIt getIt, {String? environment}) {
  // Host environment (browser or Telegram Mini App): one instance for the
  // whole app run. It owns the host theme listener and back-button wiring;
  // DevmateApp attaches it to the router, and the entry point calls `ready()`
  // after the first frame. It is never recreated or disposed by screens.
  getIt.registerSingleton<AppEnvironment>(createAppEnvironment());
  getIt.registerLazySingleton<AiSettingsRepository>(LlmSettingsRepository.new);
  getIt.registerLazySingleton<ConnectionTester>(ConnectionTesterImpl.new);
  getIt.registerLazySingleton<BackupCodec>(BackupCodecImpl.new);
  getIt.registerLazySingleton<ChatReplyParser>(ChatReplyParserImpl.new);
  getIt.registerLazySingleton<ChatSessionFactory>(ChatSessionFactoryImpl.new);
}
