import 'package:flutter/widgets.dart';

import 'app/bootstrap.dart';

/// Application entry point.
///
/// All dependency initialization and initial data loading lives in
/// [bootstrap]; this file only prepares the binding, builds the app, and
/// signals readiness to the host platform (for example the Telegram Mini
/// App) after the first frame.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final app = await bootstrap();
  runApp(app);
  WidgetsBinding.instance.addPostFrameCallback((_) => app.environment?.ready());
}
