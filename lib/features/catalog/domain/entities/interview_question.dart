/// A single interview question with a stable identifier.
///
/// Identifiers are stable across launches: built-in questions use the
/// generated catalog ids (`fe-1`, ...), user-defined ones use UUIDs. The
/// identifiers key progress scores, catalog overrides, and AI tool
/// references, so they must never be regenerated for existing data.
class InterviewQuestion {
  const InterviewQuestion(this.id, this.prompt, this.answer);

  final String id;
  final String prompt;
  final String answer;
}
