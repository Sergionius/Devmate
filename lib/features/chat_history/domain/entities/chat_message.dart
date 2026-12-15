import '../../../ai_settings/domain/entities/llm_error_kind.dart';

enum ChatMessageRole { user, assistant }

/// Immutable message snapshot shared by live chat and persisted history.
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.failed = false,
    this.errorKind,
    this.errorDetail,
  });

  final ChatMessageRole role;
  final String text;
  final bool failed;
  final LlmErrorKind? errorKind;
  final String? errorDetail;
}
