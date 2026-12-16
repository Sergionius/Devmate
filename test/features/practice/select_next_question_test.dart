import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/training/domain/entities/training_progress.dart';
import 'package:devmate/features/training/domain/usecases/select_next_question.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final empty = InterviewTopic('empty', 'Empty', '', []);
  final first = InterviewTopic('first', 'First', '', [
    const InterviewQuestion('q1', 'One', 'Answer'),
    const InterviewQuestion('q2', 'Two', 'Answer'),
  ]);
  final second = InterviewTopic('second', 'Second', '', [
    const InterviewQuestion('q3', 'Three', 'Answer'),
  ]);

  test('selects the first unanswered question in catalog order', () {
    final progress = TrainingProgress(initialScores: {'q1': 10});
    final target = nextPracticeTarget([empty, first, second], progress)!;
    expect(target.topic.id, 'first');
    expect(target.index, 1);
    expect(nextUnansweredIndex(first, progress), 1);
  });

  test('repeats the first nonempty topic once everything is answered', () {
    final progress = TrainingProgress(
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
