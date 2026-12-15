import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
// flutter_markdown_plus requires Flutter's ThemeData, not material_ui.ThemeData.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter_material;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_localization.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../ai_settings/domain/entities/llm_error_kind.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/repositories/catalog_editor.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../../domain/entities/chat_context.dart';
import '../../domain/entities/topic_draft.dart';
import '../../domain/repositories/chat_reply_parser.dart';
import '../../domain/repositories/chat_session_factory.dart';
import '../../domain/usecases/apply_chat_draft.dart';
import '../../domain/usecases/initialize_chat_session.dart';
import '../../domain/usecases/send_chat_message.dart';
import '../cubit/chat_cubit.dart';
import '../cubit/chat_state.dart';
import '../widgets/reply_preview.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.title,
    this.chatContext = const NewTopicCreationContext(),
    required this.systemPrompt,
    required this.settingsRepository,
    required this.sessionFactory,
    required this.replyParser,
    required this.intro,
    this.suggestions = const [],
    this.catalog,
    this.catalogEditor,
    this.answerRecorder,
    this.initialQuestion,
    this.initialInput,
    this.progress,
    this.historyRepository,
  });

  final String title;
  final ChatContext chatContext;
  final String systemPrompt;
  final AiSettingsRepository settingsRepository;

  final CatalogReader? catalog;
  final CatalogEditor? catalogEditor;

  final QuestionAnswerRecorder? answerRecorder;
  final String? initialQuestion;
  final String? initialInput;
  final ProgressReader? progress;
  final List<String> suggestions;
  final String intro;

  final ChatSessionFactory sessionFactory;
  final ChatReplyParser replyParser;
  final ChatHistoryAccess? historyRepository;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final ScrollController _messageScroll = ScrollController();
  bool _followLatestScheduled = false;
  bool _initialScrollScheduled = false;
  bool _messagesVisible = false;
  bool _settingsOpen = false;
  int _settleRevision = 0;
  late final ChatCubit _chatCubit;
  ChatMessage? _questionContext;

  @override
  void initState() {
    super.initState();
    _input.text = widget.initialInput ?? '';
    if (widget.initialQuestion != null) {
      _questionContext = ChatMessage(
        role: ChatMessageRole.assistant,
        text: widget.initialQuestion!,
      );
    }

    _chatCubit = ChatCubit(
      context: widget.chatContext,
      systemPrompt: widget.systemPrompt,
      catalog: widget.catalog,
      replyParser: widget.replyParser,
      initializeSession: InitializeChatSession(
        settingsRepository: widget.settingsRepository,
        sessionFactory: widget.sessionFactory,
        catalog: widget.catalog,
        progress: widget.progress,
        answerRecorder: widget.answerRecorder,
        historyRepository: widget.historyRepository,
      ),
      sendMessage: SendChatMessage(historyRepository: widget.historyRepository),
      applyChatDraft: ApplyChatDraft(
        widget.catalogEditor ??
            (widget.catalog is CatalogEditor
                ? widget.catalog as CatalogEditor
                : null),
      ),
    )..loadSettings();
  }

  Future<void> _openSettings() async {
    _settingsOpen = true;
    try {
      await context.push('/settings/ai');
      if (!mounted) return;
      await _chatCubit.reloadSettings();
    } finally {
      _settingsOpen = false;
    }
  }

  void _sendFromInput(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty ||
        _chatCubit.state.streaming ||
        !_chatCubit.sessionReady) {
      return;
    }
    final originalInput = _input.text;
    _chatCubit
        .send(
          trimmed,
          onAccepted: () {
            if (!mounted) return;
            if (_input.text == originalInput) {
              _input.clear();
            } else if (_input.text.startsWith(originalInput)) {
              _input.text = _input.text.substring(originalInput.length);
            }
            _settleAtLatest();
          },
        )
        .then((_) {
          if (mounted && _chatCubit.state.persistenceError) {
            showDevmateNotice(
              context,
              context.l10n.chatHistorySaveError,
              kind: DevmateNoticeKind.error,
            );
          }
        });
  }

  Future<void> _retry() async {
    await _chatCubit.retry();
    if (mounted && _chatCubit.state.persistenceError) {
      showDevmateNotice(
        context,
        context.l10n.chatHistorySaveError,
        kind: DevmateNoticeKind.error,
      );
    }
  }

  Future<void> _applyDraft() async {
    final outcome = await _chatCubit.applyDraft();
    if (outcome == null || !mounted) return;
    _showOutcomeNotice(outcome);
  }

  Future<void> _replaceAnswer() async {
    final outcome = await _chatCubit.replaceAnswer();
    if (outcome == null || !mounted) return;
    _showOutcomeNotice(outcome);
  }

  void _showOutcomeNotice(ChatSaveOutcome outcome) {
    final message = switch (outcome) {
      ChatSaveOutcome.contentAdded =>
        widget.chatContext.extensionTopicId == null
            ? context.l10n.createAddTopicSuccess
            : context.l10n.appendAddedSuccess(_chatCubit.appendTopicTitle!),
      ChatSaveOutcome.answerReplaced => context.l10n.answerReplaced,
      ChatSaveOutcome.saveFailed => context.l10n.createSaveError,
    };
    showDevmateNotice(
      context,
      message,
      kind: outcome == ChatSaveOutcome.saveFailed
          ? DevmateNoticeKind.error
          : DevmateNoticeKind.success,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title, overflow: TextOverflow.ellipsis),
      automaticallyImplyLeading: !kIsWeb,
      actions: [
        if (kIsWeb && widget.chatContext.conversationId != null)
          IconButton(
            tooltip: context.l10n.freeChatTitle,
            onPressed: () => context.go('/chat/free'),
            icon: const Icon(Icons.list_rounded),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: IconButton(
            tooltip: context.l10n.aiSettings,
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_rounded),
          ),
        ),
      ],
    ),
    body: BlocConsumer<ChatCubit, ChatState>(
      bloc: _chatCubit,
      listenWhen: (previous, current) => previous.messages != current.messages,
      listener: (context, state) => _followLatestIfNeeded(),
      buildWhen: (previous, current) =>
          previous.phase != current.phase ||
          previous.configured != current.configured ||
          previous.streaming != current.streaming ||
          previous.messages.length != current.messages.length ||
          previous.historyLoadFailed != current.historyLoadFailed ||
          previous.failure != current.failure ||
          previous.draft != current.draft ||
          previous.answerUpdate != current.answerUpdate ||
          previous.draftSaving != current.draftSaving,
      builder: (context, state) => switch (_chatCubit.state.phase) {
        ChatPhase.loading => const Center(
          child: DevmateSpinner(size: 28, strokeWidth: 2.5),
        ),
        ChatPhase.error => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _chatCubit.state.historyLoadFailed
                  ? context.l10n.chatHistoryReadError
                  : _settingsFailureMessage(context, state.failure),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        ChatPhase.ready => _buildChat(),
      },
    ),
  );

  String _settingsFailureMessage(BuildContext context, AppFailure? failure) {
    if (failure == null) return context.l10n.failureStorageUnavailable;
    if (failure.code == AppFailureCode.storageRead) {
      return context.l10n.chatSettingsReadError;
    }
    return context.l10n.failureMessage(failure);
  }

  Widget _buildChat() {
    if (!_chatCubit.state.configured) return _buildNotConfigured();
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Expanded(
                child: _chatCubit.state.messages.isEmpty
                    ? _buildEmpty()
                    : _buildMessages(),
              ),
              if (_chatCubit.state.answerUpdate != null &&
                  widget.chatContext.editableQuestionId != null)
                _AnswerUpdateCard(
                  update: _chatCubit.state.answerUpdate!,
                  onApply: _replaceAnswer,
                ),
              if (_chatCubit.state.draft != null && widget.catalog != null)
                _TopicDraftCard(
                  draft: _chatCubit.state.draft!,
                  saving: _chatCubit.state.draftSaving,
                  appendTitle: widget.chatContext.extensionTopicId == null
                      ? null
                      : _chatCubit.appendTopicTitle,
                  onAdd: _applyDraft,
                ),
              _buildInput(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotConfigured() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.key_rounded, size: 44, color: context.colors.lavender),
          const SizedBox(height: 16),
          Text(
            context.l10n.chatKeyRequired,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n.chatKeyRequiredDescription,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.colors.muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_rounded),
            label: Text(context.l10n.openSettings),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmpty() => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    children: [
      if (_questionContext != null) ...[
        _messageItem(_questionContext!, streaming: false, retryable: false),
        const SizedBox(height: 24),
      ],
      Eyebrow(context.l10n.chatEyebrow, color: context.colors.muted),
      const SizedBox(height: 12),
      Text(widget.intro, style: const TextStyle(fontSize: 18, height: 1.45)),
      if (widget.suggestions.isNotEmpty) ...[
        const SizedBox(height: 24),
        for (final suggestion in widget.suggestions) ...[
          _SuggestionCard(
            text: suggestion,
            onTap: () => _sendFromInput(suggestion),
            enabled: !_chatCubit.state.streaming,
          ),
          const SizedBox(height: 12),
        ],
      ],
    ],
  );

  void _settleAtLatest() {
    final revision = ++_settleRevision;
    if (_messagesVisible) {
      if (_messageScroll.hasClients) {
        setState(() => _messagesVisible = false);
      } else {
        _messagesVisible = false;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || revision != _settleRevision) return;
      if (_messageScroll.hasClients) {
        _messageScroll.jumpTo(_messageScroll.position.maxScrollExtent);
      }
      // A lazy sliver may initially estimate the height of a long outgoing
      // message. Keep the list hidden until its actual extent has been laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || revision != _settleRevision) return;
        if (_messageScroll.hasClients) {
          _messageScroll.jumpTo(_messageScroll.position.maxScrollExtent);
        }
        _initialScrollScheduled = false;
        setState(() => _messagesVisible = true);
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  void _followLatestIfNeeded() {
    if (_settingsOpen ||
        !_messageScroll.hasClients ||
        _followLatestScheduled ||
        !_messagesVisible) {
      return;
    }
    final position = _messageScroll.position;
    if (position.isScrollingNotifier.value ||
        position.maxScrollExtent - position.pixels > 48) {
      return;
    }
    final offset = position.pixels;
    _followLatestScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _followLatestScheduled = false;
      if (!mounted || !_messageScroll.hasClients) return;
      final current = _messageScroll.position;
      if (!current.isScrollingNotifier.value &&
          (current.pixels - offset).abs() <= 2) {
        _messageScroll.jumpTo(current.maxScrollExtent);
      }
    });
  }

  Widget _messageItem(
    ChatMessage message, {
    required bool streaming,
    required bool retryable,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SelectionArea(
        contextMenuBuilder: (context, selection) =>
            flutter_material.AdaptiveTextSelectionToolbar.buttonItems(
              anchors: selection.contextMenuAnchors,
              buttonItems: [
                ...selection.contextMenuButtonItems,
                flutter_material.ContextMenuButtonItem(
                  label: context.l10n.chatShare,
                  onPressed: () {
                    selection.hideToolbar();
                    _shareMessage(message);
                  },
                ),
              ],
            ),
        child: _Bubble(
          message: message,
          streaming: streaming,
          replyParser: widget.replyParser,
        ),
      ),
      if (!streaming && _messageText(message).isNotEmpty)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: GestureDetector(
            onLongPress: () => _showMessageActions(message),
            child: IconButton(
              tooltip: context.l10n.chatCopy,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: _messageText(message))),
            ),
          ),
        ),
      if (retryable)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: _retry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.l10n.chatRetry),
            style: TextButton.styleFrom(foregroundColor: context.colors.error),
          ),
        ),
    ],
  );

  String _messageText(ChatMessage message) {
    if (!message.failed) return message.text;
    final error = context.llmErrorText(
      message.errorKind ?? LlmErrorKind.connection,
    );
    return message.text.isEmpty ? error : '${message.text}\n\n$error';
  }

  Future<void> _shareMessage(ChatMessage message) async {
    final text = _messageText(message);
    if (!mounted || text.isEmpty) return;
    final size = MediaQuery.sizeOf(context);
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        sharePositionOrigin: Rect.fromLTWH(
          size.width / 2,
          size.height / 2,
          1,
          1,
        ),
      ),
    );
  }

  Future<void> _showMessageActions(ChatMessage message) async {
    final action = !kIsWeb && Theme.of(context).platform == TargetPlatform.iOS
        ? await showCupertinoModalPopup<String>(
            context: context,
            builder: (sheetContext) => CupertinoTheme(
              data: CupertinoThemeData(
                brightness: Theme.of(sheetContext).brightness,
                primaryColor: context.colors.accent,
                scaffoldBackgroundColor: context.colors.canvas,
                barBackgroundColor: context.colors.surfaceRaised,
              ),
              child: CupertinoActionSheet(
                actions: [
                  CupertinoActionSheetAction(
                    onPressed: () => Navigator.pop(sheetContext, 'copy'),
                    child: Text(context.l10n.chatCopy),
                  ),
                  CupertinoActionSheetAction(
                    onPressed: () => Navigator.pop(sheetContext, 'share'),
                    child: Text(context.l10n.chatShare),
                  ),
                ],
                cancelButton: CupertinoActionSheetAction(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(context.l10n.cancelAction),
                ),
              ),
            ),
          )
        : await showModalBottomSheet<String>(
            context: context,
            builder: (sheetContext) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.copy_rounded),
                    title: Text(context.l10n.chatCopy),
                    onTap: () => Navigator.pop(sheetContext, 'copy'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.share_rounded),
                    title: Text(context.l10n.chatShare),
                    onTap: () => Navigator.pop(sheetContext, 'share'),
                  ),
                ],
              ),
            ),
          );
    if (!mounted || action == null) return;
    final text = _messageText(message);
    if (text.isEmpty) return;
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: text));
    } else if (action == 'share') {
      await _shareMessage(message);
    }
  }

  Widget _buildMessages() {
    final messages = _chatCubit.state.messages;
    if (!_messageScroll.hasClients && !_initialScrollScheduled) {
      _initialScrollScheduled = true;
      _settleAtLatest();
    }
    return Opacity(
      opacity: _messagesVisible ? 1 : 0,
      child: ListView.builder(
        controller: _messageScroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        itemCount: messages.length + (_questionContext == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (_questionContext != null && index == 0) {
            return _messageItem(
              _questionContext!,
              streaming: false,
              retryable: false,
            );
          }
          final messageIndex = index - (_questionContext == null ? 0 : 1);
          final message = messages[messageIndex];
          final isLast = messageIndex == messages.length - 1;
          if (!isLast) {
            return _messageItem(message, streaming: false, retryable: false);
          }
          return BlocSelector<ChatCubit, ChatState, ChatMessage?>(
            bloc: _chatCubit,
            selector: (state) =>
                state.messages.isEmpty ? null : state.messages.last,
            builder: (context, latest) => _messageItem(
              latest ?? message,
              streaming: _chatCubit.state.streaming,
              retryable: _chatCubit.retryPrompt != null,
            ),
          );
        },
      ),
    );
  }

  KeyEventResult _handleInputKey(FocusNode node, KeyEvent event) {
    if ((!kIsWeb && defaultTargetPlatform != TargetPlatform.macOS) ||
        event is! KeyDownEvent ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.numpadEnter) ||
        HardwareKeyboard.instance.isShiftPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        _input.value.composing != TextRange.empty) {
      return KeyEventResult.ignored;
    }
    _sendFromInput(_input.text);
    return KeyEventResult.handled;
  }

  Widget _buildInput() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: context.colors.surface,
              border: Border.all(color: context.colors.border),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Focus(
              canRequestFocus: false,
              onKeyEvent: _handleInputKey,
              child: TextField(
                controller: _input,
                focusNode: _inputFocus,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                enabled: !_chatCubit.state.streaming,
                style: TextStyle(
                  color: context.colors.primary,
                  fontSize: 16,
                  height: 1.4,
                ),
                decoration: InputDecoration(
                  filled: false,
                  hintText: context.l10n.chatInputHint,
                  hintStyle: TextStyle(color: context.colors.muted),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _SendButton(
          onPressed: () => _sendFromInput(_input.text),
          enabled: !_chatCubit.state.streaming,
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _messageScroll.dispose();
    _input.dispose();
    _inputFocus.dispose();
    _chatCubit.close();
    super.dispose();
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.text,
    required this.onTap,
    required this.enabled,
  });

  final String text;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: DevmateRadii.controlBorder,
      side: BorderSide(color: context.colors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: DevmatePressable(
      borderRadius: DevmateRadii.controlBorder,
      enabled: enabled,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: DevmateSpacing.lg,
          vertical: 14,
        ),
        child: Text(text, style: const TextStyle(fontSize: 15, height: 1.4)),
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.streaming,
    required this.replyParser,
  });

  final ChatMessage message;
  final bool streaming;
  final ChatReplyParser replyParser;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatMessageRole.user;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: math.min(
            MediaQuery.of(context).size.width * (isUser ? 0.82 : 0.94),
            620,
          ),
        ),
        decoration: BoxDecoration(
          color: isUser ? context.colors.accent : context.colors.surface,
          border: isUser ? null : Border.all(color: context.colors.border),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
        ),
        child: isUser
            ? Text(
                message.text,
                style: TextStyle(
                  color: context.colors.accentInk,
                  fontSize: 15.5,
                  height: 1.45,
                ),
              )
            : _assistantBody(context),
      ),
    );
  }

  Future<void> _openLink(BuildContext context, String? href) async {
    final uri = Uri.tryParse(href ?? '');
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (error) {
      debugPrint('Chat: failed to open link: $error');
    }
    if (context.mounted) {
      showDevmateNotice(
        context,
        context.l10n.chatLinkOpenError,
        kind: DevmateNoticeKind.error,
      );
    }
  }

  Widget _assistantBody(BuildContext context) {
    final errorKind = message.errorKind;
    final errorText = errorKind == null
        ? null
        : context.llmErrorText(errorKind);
    final text = errorText == null
        ? message.text
        : message.text.isEmpty
        ? errorText
        : '${message.text}\n\n$errorText';
    if (text.isEmpty && streaming) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: DevmateDotsLoader(dotSize: 7),
      );
    }
    if (!streaming) {
      final preview = replyPreviewMarkdown(text, replyParser);
      if (preview != null) {
        return MarkdownBody(
          data: preview,
          onTapLink: (_, href, _) => _openLink(context, href),
          softLineBreak: true,
          shrinkWrap: true,
          styleSheet: _assistantMarkdownStyle(context),
        );
      }
    }
    final markdown = _assistantMarkdownStyle(context);
    return MarkdownBody(
      data: streaming ? '$text ▍' : text,
      onTapLink: (_, href, _) => _openLink(context, href),
      styleSheet: markdown,
      softLineBreak: true,
      shrinkWrap: true,
    );
  }

  MarkdownStyleSheet _assistantMarkdownStyle(BuildContext context) =>
      MarkdownStyleSheet.fromTheme(flutter_material.Theme.of(context)).copyWith(
        p: TextStyle(
          color: context.colors.primary,
          fontSize: 15.5,
          height: 1.5,
        ),
        strong: TextStyle(
          color: context.colors.primary,
          fontSize: 15.5,
          fontWeight: FontWeight.bold,
        ),
        em: TextStyle(
          color: context.colors.primary,
          fontSize: 15.5,
          fontStyle: FontStyle.italic,
        ),
        h1: TextStyle(
          color: context.colors.primary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        h2: TextStyle(
          color: context.colors.primary,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        h3: TextStyle(
          color: context.colors.primary,
          fontSize: 16.5,
          fontWeight: FontWeight.bold,
        ),
        listBullet: TextStyle(
          color: context.colors.primary,
          fontSize: 15.5,
          height: 1.5,
        ),
        code: TextStyle(
          color: context.colors.accent,
          backgroundColor: context.colors.canvas,
          fontSize: 14,
        ),
        codeblockDecoration: BoxDecoration(
          color: context.colors.canvas,
          border: Border.all(color: context.colors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        blockquote: TextStyle(
          color: context.colors.primary,
          fontSize: 15.5,
          height: 1.5,
        ),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: context.colors.lavender, width: 3),
          ),
        ),
        a: TextStyle(color: context.colors.lavender),
        tableHead: TextStyle(
          color: context.colors.primary,
          fontSize: 14,
          fontWeight: FontWeight.bold,
          height: 1.35,
        ),
        tableBody: TextStyle(
          color: context.colors.primary,
          fontSize: 14,
          height: 1.35,
        ),
        tableBorder: TableBorder.all(color: context.colors.border),
        tableCellsPadding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 9,
        ),
        tableHeadCellsDecoration: BoxDecoration(
          color: context.colors.surfaceRaised,
        ),
        blockSpacing: 10,
      );
}

class _TopicDraftCard extends StatelessWidget {
  const _TopicDraftCard({
    required this.draft,
    required this.saving,
    required this.onAdd,
    required this.appendTitle,
  });

  final TopicDraft draft;
  final bool saving;
  final VoidCallback onAdd;

  final String? appendTitle;

  @override
  Widget build(BuildContext context) {
    final appendTitle = this.appendTitle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.surface,
          border: Border.all(color: context.colors.accent),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appendTitle ?? (draft.title ?? ''),
              style: TextStyle(
                color: context.colors.primary,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (appendTitle == null &&
                (draft.description?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 6),
              Text(
                draft.description!,
                style: TextStyle(
                  color: context.colors.muted,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              '${draft.questions.length} ${context.l10n.createAddedQuestionsSuffix(draft.questions.length)}',
              style: TextStyle(color: context.colors.lavender, fontSize: 14),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: saving ? null : onAdd,
                icon: const Icon(Icons.library_add_rounded),
                label: Text(
                  appendTitle == null
                      ? context.l10n.createAddTopic
                      : context.l10n.appendAddTopic(appendTitle),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerUpdateCard extends StatelessWidget {
  const _AnswerUpdateCard({required this.update, required this.onApply});

  final AnswerUpdate update;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border.all(color: context.colors.accent),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.answerUpdateCardTitle,
            style: TextStyle(
              color: context.colors.primary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (update.prompt.isNotEmpty) ...[
            Text(
              context.l10n.answerUpdatePromptLabel,
              style: TextStyle(color: context.colors.muted, fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              update.prompt,
              style: TextStyle(
                color: context.colors.primary,
                fontSize: 15,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            context.l10n.editAnswerLabel,
            style: TextStyle(color: context.colors.muted, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            update.answer,
            style: TextStyle(
              color: context.colors.primary,
              fontSize: 15,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onApply,
              icon: const Icon(Icons.check_rounded),
              label: Text(context.l10n.answerUpdateButton),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.onPressed, required this.enabled});

  final VoidCallback onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    height: 48,
    child: Material(
      color: enabled ? context.colors.accent : context.colors.surface,
      shape: CircleBorder(
        side: BorderSide(
          color: enabled ? context.colors.accent : context.colors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: DevmatePressable(
        haptic: DevmateHapticImpact.light,
        borderRadius: BorderRadius.circular(24),
        enabled: enabled,
        onTap: onPressed,
        child: Center(
          child: Icon(
            Icons.arrow_upward_rounded,
            size: 24,
            color: enabled ? context.colors.accentInk : context.colors.muted,
          ),
        ),
      ),
    ),
  );
}
