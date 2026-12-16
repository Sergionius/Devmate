import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

import '../../features/chat/domain/repositories/chat_reply_parser.dart';
import '../../features/vacancy/domain/usecases/generate_vacancy_questions.dart';
import 'injection.config.dart';

/// Application-wide dependency container.
///
/// `get_it` is only used at application composition boundaries (bootstrap and
/// router); business logic and Cubits receive dependencies through constructors.
final GetIt getIt = GetIt.instance;

@module
abstract class AppModule {
  @injectable
  GenerateVacancyQuestions generateVacancyQuestions(ChatReplyParser parser) =>
      GenerateVacancyQuestions(parser);
}

/// Registers application dependencies into [container], defaulting to the
/// process-wide [getIt] used by bootstrap.
///
/// [environment] selects an injectable environment: [Environment.prod] (the
/// default) for the running app or [Environment.test] for tests. Tests should
/// pass a fresh [GetIt.asNewInstance] so registrations and owned resources are
/// isolated from production and from other tests.
@InjectableInit(
  preferRelativeImports: true,
  asExtension: true,
  // Secure storage is provided by ExternalModule; its package dependency is
  // checked at runtime when a generated settings repository is resolved.
  ignoreUnregisteredTypesInPackages: [
    'flutter_secure_storage',
    'devmate/features/catalog/domain/repositories/catalog_repository.dart',
    'devmate/features/training/domain/repositories/progress_repository.dart',
  ],
)
Future<void> configureDependencies({
  GetIt? container,
  String? environment,
}) async {
  (container ?? getIt).init(environment: environment ?? Environment.prod);
}
