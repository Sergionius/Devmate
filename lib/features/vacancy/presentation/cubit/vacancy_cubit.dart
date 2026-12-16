import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/entities/search_configuration.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../catalog/domain/repositories/catalog_editor.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat/domain/entities/chat_context.dart';
import '../../../chat/domain/entities/topic_draft.dart';
import '../../../chat/domain/repositories/chat_session.dart';
import '../../../chat/domain/repositories/chat_session_factory.dart';
import '../../domain/usecases/generate_vacancy_questions.dart';
import 'vacancy_state.dart';

@injectable
class VacancyCubit extends Cubit<VacancyState> {
  VacancyCubit({
    required this._settings,
    required CatalogReader catalog,
    required this._catalogEditor,
    required this._sessionFactory,
    required this._generateQuestions,
  }) : _catalog = catalog,
       super(VacancyState(topics: List.unmodifiable(catalog.topics))) {
    _catalogSubscription = _catalog.updates.listen(_syncTopics);
    _syncTopics();
  }

  final AiSettingsRepository _settings;
  final CatalogReader _catalog;
  final CatalogEditor _catalogEditor;
  final ChatSessionFactory _sessionFactory;
  final GenerateVacancyQuestions _generateQuestions;
  StreamSubscription<void>? _catalogSubscription;
  int _generation = 0;
  ChatSessionPort? _activeSession;
  bool _disposed = false;

  VacancyPhase get phase => state.phase;
  VacancyFailure? get error => state.error;
  TopicDraft? get draft => state.draft;
  List<(String prompt, String answer)> get questions => state.questions;

  void _syncTopics([Object? _]) {
    if (isClosed) return;
    final topics = List<InterviewTopic>.unmodifiable(_catalog.topics);
    final selectedExists =
        state.selectedTopicId.isEmpty ||
        topics.any((topic) => topic.id == state.selectedTopicId);
    emit(
      state.copyWith(
        topics: topics,
        selectedTopicId: selectedExists ? state.selectedTopicId : '',
        error: selectedExists ? state.error : VacancyFailure.missingTopic,
      ),
    );
  }

  void selectTopic(String topicId) {
    if (topicId.isNotEmpty &&
        !_catalog.topics.any((topic) => topic.id == topicId)) {
      emit(state.copyWith(error: VacancyFailure.missingTopic));
      return;
    }
    emit(state.copyWith(selectedTopicId: topicId, error: null));
  }

  void cancelGeneration() {
    _generation++;
    _activeSession?.dispose();
    _activeSession = null;
    final keepPreview =
        state.phase == VacancyPhase.preview ||
        state.phase == VacancyPhase.saving;
    emit(
      state.copyWith(
        phase: state.phase == VacancyPhase.generating
            ? VacancyPhase.idle
            : state.phase,
        draft: keepPreview ? state.draft : null,
        questions: keepPreview ? state.questions : const [],
        error: null,
      ),
    );
  }

  Future<Result<void>> generate(String text, String instruction) async {
    if (state.phase == VacancyPhase.generating ||
        state.phase == VacancyPhase.saving ||
        text.trim().isEmpty) {
      return const Failure(ValidationFailure.malformed());
    }
    final generation = ++_generation;
    emit(
      state.copyWith(
        phase: VacancyPhase.generating,
        error: null,
        draft: null,
        questions: const [],
      ),
    );
    ChatSessionPort? session;
    try {
      final configResult = await _settings.load();
      if (configResult case Failure<LlmSettings>(:final failure)) {
        return _generationFailed(
          generation,
          VacancyFailure.generation,
          failure,
        );
      }
      final config = (configResult as Success<LlmSettings>).value;
      if (!config.isConfigured) {
        return _generationFailed(
          generation,
          VacancyFailure.notConfigured,
          const ConfigurationFailure.missing(),
        );
      }
      final searchResult = await _settings.loadSearchConfiguration();
      if (searchResult case Failure<SearchConfiguration>(:final failure)) {
        return _generationFailed(
          generation,
          VacancyFailure.generation,
          failure,
        );
      }
      final search = (searchResult as Success<SearchConfiguration>).value;
      if (_disposed || generation != _generation) {
        return const Failure(CancellationFailure());
      }
      session = _sessionFactory.create(
        ChatSessionRequest(
          settings: config,
          systemPrompt: instruction,
          context: const NewTopicCreationContext(),
          searchConfiguration: search,
        ),
      );
      _activeSession = session;
      final generated = await _generateQuestions(session, text.trim());
      if (_disposed || generation != _generation) {
        return const Failure(CancellationFailure());
      }
      if (generated case Failure<TopicDraft>(:final failure)) {
        final reason =
            failure is VacancyGenerationFailure &&
                failure.reason == VacancyGenerationFailureReason.invalidReply
            ? VacancyFailure.invalidReply
            : VacancyFailure.generation;
        return _generationFailed(generation, reason, failure);
      }
      final parsed = (generated as Success<TopicDraft>).value;
      final immutableDraft = TopicDraft(
        parsed.title,
        parsed.description,
        List.unmodifiable(parsed.questions),
      );
      emit(
        state.copyWith(
          phase: VacancyPhase.preview,
          draft: immutableDraft,
          questions: immutableDraft.questions,
        ),
      );
      return const Result<void>.success(null);
    } catch (error, stackTrace) {
      if (!_disposed && generation == _generation) {
        emit(state.copyWith(phase: VacancyPhase.idle));
      }
      Error.throwWithStackTrace(error, stackTrace);
    } finally {
      if (identical(session, _activeSession)) {
        session?.dispose();
        _activeSession = null;
      }
    }
  }

  Result<void> _generationFailed(
    int generation,
    VacancyFailure reason,
    AppFailure failure,
  ) {
    if (!_disposed && generation == _generation) {
      emit(state.copyWith(phase: VacancyPhase.idle, error: reason));
    }
    return Failure(failure);
  }

  void removeQuestion(int index) {
    if (state.phase != VacancyPhase.preview) return;
    final updated = [...state.questions]..removeAt(index);
    emit(state.copyWith(questions: List.unmodifiable(updated)));
  }

  void updateQuestion(int index, String prompt, String answer) {
    if (state.phase != VacancyPhase.preview) return;
    final updated = [...state.questions];
    updated[index] = (prompt.trim(), answer.trim());
    emit(state.copyWith(questions: List.unmodifiable(updated)));
  }

  Future<Result<void>> save({
    String? topicId,
    String? title,
    String description = '',
  }) async {
    if (state.phase != VacancyPhase.preview ||
        state.questions.isEmpty ||
        state.questions.any((q) => q.$1.isEmpty || q.$2.isEmpty) ||
        (topicId == null && (title?.trim().isEmpty ?? true))) {
      emit(state.copyWith(error: VacancyFailure.invalidDraft));
      return const Failure(ValidationFailure.malformed());
    }
    if (topicId != null && _catalog.topicById(topicId) == null) {
      emit(state.copyWith(error: VacancyFailure.missingTopic));
      return const Failure(ValidationFailure.malformed());
    }
    final questions = state.questions;
    emit(state.copyWith(phase: VacancyPhase.saving, error: null));
    final result = topicId != null
        ? await _catalogEditor.appendQuestions(topicId, questions)
        : (await _catalogEditor.createTopic(
            title!.trim(),
            description.trim(),
            questions,
          )).fold<Result<void>>(
            (_) => const Result<void>.success(null),
            Failure.new,
          );
    if (result case Failure<void>(:final failure)) {
      if (!_disposed) {
        emit(
          state.copyWith(
            phase: VacancyPhase.preview,
            error: VacancyFailure.save,
          ),
        );
      }
      return Failure(failure);
    }
    if (!_disposed) {
      emit(VacancyState(topics: List.unmodifiable(_catalog.topics)));
    }
    return const Result<void>.success(null);
  }

  @override
  Future<void> close() async {
    _disposed = true;
    _generation++;
    _activeSession?.dispose();
    _activeSession = null;
    await _catalogSubscription?.cancel();
    _catalogSubscription = null;
    return super.close();
  }
}
