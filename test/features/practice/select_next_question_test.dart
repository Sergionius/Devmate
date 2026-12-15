import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/practice/domain/usecases/select_next_question.dart';
import 'package:devmate/features/training/domain/entities/training_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const empty = InterviewTopic('empty', 'Empty', '', []);
  const first = InterviewTopic('first', 'First', '', [
    InterviewQuestion('q1', 'One', 'Answer'),
    InterviewQuestion('q2', 'Two', 'Answer'),
  ]);
  const second = InterviewTopic('second', 'Second', '', [
    InterviewQuestion('q3', 'Three', 'Answer'),
  ]);

  test('selects the first unanswered question in catalog order', () {
    const progress = TrainingProgress(initialScores: {'q1': 10});
    final target = nextPracticeTarget([empty, first, second], progress)!;
    expect(target.topic.id, 'first');
    expect(target.index, 1);
    expect(nextUnansweredIndex(first, progress), 1);
  });

  test('repeats the first nonempty topic once everything is answered', () {
    const progress = TrainingProgress(
      initialScores: {'q1': 10, 'q2': 5, 'q3': 10},
    );
    final target = nextPracticeTarget([empty, first, second], progress)!;
    expect(target.topic.id, 'first');
    expect(target.index, 0);
    expect(nextUnansweredIndex(first, progress), 0);
  });

  test('returns null when the catalog contains no questions', () {
    expect(nextPracticeTarget([empty], TrainingProgress.empty), isNull);
  });
}
