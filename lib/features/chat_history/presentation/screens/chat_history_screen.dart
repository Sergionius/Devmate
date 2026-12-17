import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/entities/chat_summary.dart';
import '../cubit/chat_history_cubit.dart';
import '../cubit/chat_history_state.dart';

class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  ChatHistoryCubit get _cubit => context.read<ChatHistoryCubit>();
  bool _checkedInitialHistory = false;

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  void _reload() => _cubit.load();

  Future<void> _newChat({bool fromEmptyHistory = false}) async {
    if (_cubit.state.busy) return;
    try {
      final result = await _cubit.create();
      if (!mounted) return;
      final ChatSummary chat;
      switch (result) {
        case Success<ChatSummary>(:final value):
          chat = value;
        case Failure<ChatSummary>(:final failure):
          if (failure is! CancellationFailure) _showWriteError();
          return;
      }
      await context.push('/chat/free/${chat.id}');
      final removal = await _cubit.removeIfEmpty(chat.id);
      if (!mounted) return;
      final removed = switch (removal) {
        Success<bool>(:final value) => value,
        Failure<bool>() => false,
      };
      if (removal.isFailure) _showWriteError();
      if (fromEmptyHistory && removed && context.canPop()) {
        context.pop();
      } else {
        _reload();
      }
    } finally {
      _cubit.finishCreation();
    }
  }

  void _showWriteError() => showDevmateNotice(
    context,
    context.l10n.chatHistoryWriteError,
    kind: DevmateNoticeKind.error,
  );

  Future<void> _open(ChatSummary chat) async {
    await context.push('/chat/free/${chat.id}');
    if (mounted) _reload();
  }

  Future<void> _delete(ChatSummary chat) async {
    final confirmed = await showDevmateConfirm(
      context,
      title: context.l10n.chatDeleteTitle,
      message: context.l10n.chatDeleteWarning,
      confirmLabel: context.l10n.chatDeleteTitle,
      cancelLabel: context.l10n.cancelAction,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    await _cubit.delete(chat.id);
    if (mounted && _cubit.state.writeError) _showWriteError();
  }

  bool _isIos(BuildContext context) =>
      !kIsWeb && Theme.of(context).platform == TargetPlatform.iOS;

  bool _isAndroid(BuildContext context) =>
      !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

  Widget _chatTile(BuildContext context, ChatSummary chat, String date) {
    final tile = ListTile(
      title: Text(
        chat.title.isEmpty ? context.l10n.chatNew : chat.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(date),
      onTap: () => _open(chat),
      trailing: _isIos(context)
          ? null
          : IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: context.l10n.chatDeleteTitle,
              onPressed: () => _delete(chat),
            ),
    );
    if (!_isIos(context)) {
      return Card(
        // Desktop/web hover and press ink must stay inside the rounded card:
        // without clipping the ListTile highlight paints square corners over
        // the themed rounded shape.
        clipBehavior: Clip.antiAlias,
        // The shared card theme sets a zero margin, so desktop/web lists add
        // their own tile spacing, matching the iOS branch below.
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: tile,
      );
    }

    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: context.l10n.chatDeleteTitle): () =>
            _delete(chat),
      },
      child: Dismissible(
        key: ValueKey(chat.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) async {
          await _delete(chat);
          return false; // The repository reload removes the row after confirmation.
        },
        background: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsetsDirectional.only(end: 20),
          alignment: AlignmentDirectional.centerEnd,
          decoration: BoxDecoration(
            color: context.colors.error,
            borderRadius: DevmateRadii.cardBorder,
          ),
          child: const Icon(CupertinoIcons.delete, color: Colors.white),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Material(
            color: context.colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: DevmateRadii.cardBorder,
              side: BorderSide(color: context.colors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: tile,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ChatHistoryCubit, ChatHistoryState>(
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: Text(context.l10n.freeChatTitle),
            actions: [
              if (!_isAndroid(context))
                IconButton(
                  tooltip: context.l10n.chatNew,
                  onPressed: state.busy ? null : _newChat,
                  icon: Icon(
                    _isIos(context)
                        ? CupertinoIcons.square_pencil
                        : Icons.add_rounded,
                  ),
                ),
            ],
          ),
          floatingActionButton: _isAndroid(context)
              ? FloatingActionButton.extended(
                  onPressed: state.busy ? null : _newChat,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(context.l10n.chatNew),
                )
              : null,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Builder(
                builder: (context) {
                  if (state.readError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(context.l10n.chatHistoryReadError),
                          TextButton(
                            onPressed: _reload,
                            child: Text(context.l10n.chatRetry),
                          ),
                        ],
                      ),
                    );
                  }
                  if (state.loading) {
                    return const Center(
                      child: DevmateSpinner(size: 28, strokeWidth: 2.5),
                    );
                  }
                  final chats = state.chats;
                  if (!_checkedInitialHistory) {
                    _checkedInitialHistory = true;
                    if (chats.isEmpty) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _newChat(fromEmptyHistory: true);
                      });
                    }
                  }
                  if (chats.isEmpty) {
                    if (state.busy) {
                      return const Center(
                        child: DevmateSpinner(size: 28, strokeWidth: 2.5),
                      );
                    }
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          context.l10n.chatHistoryEmpty,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      12,
                      12,
                      _isAndroid(context) ? 88 : 16,
                    ),
                    itemCount: chats.length,
                    itemBuilder: (context, index) {
                      final chat = chats[index];
                      final date = MaterialLocalizations.of(context)
                          .formatMediumDate(chat.updatedAt.toLocal());
                      return _chatTile(context, chat, date);
                    },
                  );
                },
              ),
            ),
          ),
        ),
      );
}
