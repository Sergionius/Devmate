import 'package:devmate/features/training/domain/usecases/record_answer.dart';
import 'package:devmate/features/training/domain/usecases/restore_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mergeScores', () {
    test('keeps the better score per question', () {
      expect(
        mergeScores({'a': 5, 'b': 10, 'c': 5}, {'a': 10, 'b': 5, 'd': 10}),
        {'a': 10, 'b': 10, 'c': 5, 'd': 10},
      );
    });

    test('incoming wins ties and unknown questions pass through', () {
      expect(mergeScores({'a': 5}, {'a': 5}), {'a': 5});
      expect(mergeScores({}, {'n': 10}), {'n': 10});
      expect(mergeScores({'old': 10}, {}), {'old': 10});
    });
  });

  group('sanitizeRestoredScores', () {
    test('drops entries with unexpected values', () {
      expect(sanitizeRestoredScores({'a': 5, 'b': 10, 'c': 7, 'd': 0}), {
        'a': 5,
        'b': 10,
      });
    });

    test('restricts to known ids when the catalog is available', () {
      expect(
        sanitizeRestoredScores({'known': 10, 'ghost': 5}, knownIds: {'known'}),
        {'known': 10},
      );
    });
  });

  test('recorded answers follow the 5/10 XP rules', () {
    // First answer as "needs review".
    expect(applyRecordedAnswer(const {}, 'q1', knewAnswer: false), {'q1': 5});
    // Repeating never adds points, a better score wins.
    expect(applyRecordedAnswer(const {'q1': 5}, 'q1', knewAnswer: false), {
      'q1': 5,
    });
    expect(applyRecordedAnswer(const {'q1': 5}, 'q1', knewAnswer: true), {
      'q1': 10,
    });
    // A 10 XP score cannot decrease after a later assessment.
    expect(applyRecordedAnswer(const {'q1': 10}, 'q1', knewAnswer: false), {
      'q1': 10,
    });
    // Entries outside the catalog are dropped from the result.
    expect(
      applyRecordedAnswer(
        const {'q1': 5, 'ghost': 10},
        'q1',
        knewAnswer: true,
        knownIds: {'q1'},
      ),
      {'q1': 10},
    );
  });
}
