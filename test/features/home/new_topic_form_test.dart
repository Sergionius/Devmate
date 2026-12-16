import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/home/presentation/widgets/new_topic_form.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows a save error when creating a topic fails', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NewTopicForm(
            onCreateTopic: (_, _) async =>
                const Result.failure(StorageFailure.write()),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).first, 'My topic');
    await tester.tap(find.text('Add topic'));
    await tester.pumpAndSettle();

    expect(find.text('Failed to save the topic. Try again.'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('My topic'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
