import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../training/domain/entities/practice_target.dart';
import '../../../training/domain/usecases/select_next_question.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';
import '../widgets/brand_header.dart';
import '../widgets/home_cards.dart';
import '../widgets/new_topic_form.dart';
import '../widgets/topic_tiles.dart';

/// Home screen: continue-training entry, stats, AI cards and the topic
/// library.
///
/// Catalog and progress snapshots are supplied by the route-scoped
/// [HomeCubit]; this screen keeps scrolling, dialogs, and navigation local.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.aiDisabled = false});

  final bool aiDisabled;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PrimaryScrollController(
      controller: _scrollController,
      // Lets the iOS status-bar tap scroll the home list back to top.
      child: Scaffold(
        body: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, homeState) {
            final topics = homeState.topics;
            final progress = homeState.progress;
            final total = topics.fold<int>(
              0,
              (sum, topic) => sum + topic.questions.length,
            );
            final aiDisabled = widget.aiDisabled;
            final webLike = devmateIsWebLike;
            if (homeState.progressLoading) {
              return const Center(
                child: DevmateSpinner(size: 28, strokeWidth: 2.5),
              );
            }
            final scrollArea = Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Scrollbar(
                  controller: _scrollController,
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      if (webLike) ...[
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
                          sliver: SliverToBoxAdapter(
                            child: BrandHeader(
                              onOpenSettings: () => context.push('/settings'),
                              onOpenSearch: () => context.push('/search'),
                            ),
                          ),
                        ),
                      ] else
                        SliverAppBar(
                          backgroundColor: context.colors.canvas,
                          surfaceTintColor: Colors.transparent,
                          automaticallyImplyLeading: false,
                          floating: true,
                          pinned: false,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              'assets/branding/devmate_source.png',
                              width: 30,
                              height: 30,
                              fit: BoxFit.contain,
                              semanticLabel: context.l10n.logoSemantics,
                            ),
                          ),
                          title: GestureDetector(
                            onTap: _scrollToTop,
                            child: const Text('devmate'),
                          ),
                          actions: [
                            IconButton(
                              tooltip: context.l10n.searchTitle,
                              onPressed: () => context.push('/search'),
                              icon: Icon(
                                Icons.search_rounded,
                                size: 23,
                                color: context.colors.muted,
                              ),
                            ),
                            IconButton(
                              tooltip: context.l10n.settingsTitle,
                              onPressed: () => context.push('/settings'),
                              icon: Icon(
                                Icons.settings_rounded,
                                size: 21,
                                color: context.colors.muted,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          webLike ? 38 : 22,
                          24,
                          24,
                        ),
                        sliver: SliverList.list(
                          children: [
                            if (!webLike) const SizedBox(height: 16),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final intro = HomeIntro(
                                  onStart: total == 0
                                      ? null
                                      : () => _continue(context),
                                );
                                final progressPanel = HomeProgressPanel(
                                  completed: progress.completed,
                                  total: total,
                                  points: progress.points,
                                );
                                if (constraints.maxWidth < 700) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      intro,
                                      const SizedBox(height: 24),
                                      progressPanel,
                                    ],
                                  );
                                }
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(flex: 6, child: intro),
                                    const SizedBox(width: 32),
                                    Expanded(flex: 4, child: progressPanel),
                                  ],
                                );
                              },
                            ),
                            if (homeState.progressLoadFailed) ...[
                              const SizedBox(height: 16),
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline,
                                        color: context.colors.error,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          context.l10n.progressLoadError,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: context
                                            .read<HomeCubit>()
                                            .loadProgress,
                                        child: Text(context.l10n.retry),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            if (!aiDisabled) ...[
                              const FreeChatCard(),
                              const SizedBox(height: 12),
                              const CreateTopicCard(),
                              const SizedBox(height: 12),
                              VacancyCard(
                                onTap: () => context.push('/vacancy'),
                              ),
                            ],
                            const SizedBox(height: 40),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Eyebrow(
                                        context.l10n.libraryEyebrow,
                                        color: context.colors.muted,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        context.l10n.chooseTopic,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  context.l10n.totalQuestions(total),
                                  style: TextStyle(color: context.colors.muted),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                          ],
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                        sliver: SliverLayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.crossAxisExtent >= 700
                                ? 2
                                : 1;
                            return SliverGrid.builder(
                              itemCount: topics.length + 1,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisSpacing: DevmateSpacing.md,
                                    crossAxisSpacing: DevmateSpacing.md,
                                    mainAxisExtent:
                                        146 *
                                        MediaQuery.textScalerOf(context)
                                            .scale(1)
                                            .clamp(1, 2),
                                  ),
                              itemBuilder: (context, index) {
                                if (index == topics.length) {
                                  return AddTopicTile(onTap: _addTopic);
                                }
                                final topic = topics[index];
                                return TopicTile(
                                  topic: topic,
                                  number: index + 1,
                                  completed: progress.completedIn(topic),
                                  onTap: () =>
                                      context.push('/topic/${topic.id}'),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
            // Web keeps the old SafeArea layout; mobile slivers already
            // consume the top inset via SliverAppBar.
            return webLike ? SafeArea(child: scrollArea) : scrollArea;
          },
        ),
      ),
    );
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels <= position.minScrollExtent) return;
    _scrollController.animateTo(
      position.minScrollExtent,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _addTopic() async {
    final topic = await showDevmateForm<InterviewTopic>(
      context: context,
      title: context.l10n.createAddTopic,
      builder: (_) =>
          NewTopicForm(onCreateTopic: context.read<HomeCubit>().createTopic),
    );
    if (!mounted || topic == null) return;
    unawaited(context.push('/topic/${topic.id}/edit'));
  }

  void _continue(BuildContext context) {
    final state = context.read<HomeCubit>().state;
    final target = nextPracticeTarget(state.topics, state.progress);
    if (target == null) return;
    _openPractice(context, target);
  }

  void _openPractice(BuildContext context, PracticeTarget target) {
    context.push('/topic/${target.topic.id}/practice/${target.index}');
  }
}
