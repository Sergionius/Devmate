import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

import 'external_module.dart';
import 'injection.config.dart';

/// Application-wide dependency container.
///
/// `get_it` is only used at composition boundaries (bootstrap, the router,
/// screens creating their scoped dependencies); business logic and Cubits
/// receive every dependency through constructors.
final GetIt getIt = GetIt.instance;

/// Registers all application dependencies into [getIt].
///
/// [environment] selects an injectable environment: [Environment.prod] (the
/// default) for the running application or [Environment.test] for an
/// isolated test configuration. External dependencies that injectable cannot
/// generate are registered first, so generated factories may reference them.
///
/// Tests that need a fully isolated container can reset it with
/// `getIt.reset()` and re-register only the fakes under test, without
/// touching the production registrations.
@InjectableInit(preferRelativeImports: true, asExtension: true)
Future<void> configureDependencies({String? environment}) async {
  registerExternalDependencies(getIt, environment: environment);
  getIt.init(environment: environment);
}
