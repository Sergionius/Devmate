import 'package:bloc/bloc.dart';

import '../../../../core/result/result.dart';

import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/entities/search_configuration.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/repositories/catalog_editor.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat/domain/entities/chat_context.dart';
import '../../../chat/domain/entities/topic_draft.dart';
import '../../../chat/domain/repositories/chat_session.dart';
import '../../../chat/domain/repositories/chat_session_factory.dart';
import '../../domain/usecases/generate_vacancy_questions.dart';
import 'vacancy_state.dart';

class VacancyCubit extends Cubit<VacancyState> {
  VacancyCubit({
    required this.settings,
    required this.catalog,
    required this.catalogEditor,
    required this._sessionFactory,
    required this._generateQuestions,
  }) : super(const VacancyState());

  final AiSettingsRepository settings;
  final CatalogReader catalog;
  final CatalogEditor catalogEditor;
  final ChatSessionFactory _sessionFactory;
  final GenerateVacancyQuestions _generateQuestions;
  int _generation = 0;
  ChatSessionPort? _activeSession;
  bool _disposed = false;

  VacancyPhase get phase => state.phase;
  VacancyFailure? get error => state.error;
  TopicDraft? get draft => state.draft;
  List<(String prompt, String answer)> get questions => state.questions;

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

  Future<void> generate(String text, String instruction) async {
    if (state.phase == VacancyPhase.generating ||
        state.phase == VacancyPhase.saving ||
        text.trim().isEmpty) {
      return;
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
      final configResult = await settings.load();
      if (configResult case Failure<LlmSettings>()) {
        throw VacancyFailure.generation;
      }
      final config = (configResult as Success<LlmSettings>).value;
      if (!config.isConfigured) throw VacancyFailure.notConfigured;
      final searchResult = await settings.loadSearchConfiguration();
      if (searchResult case Failure<SearchConfiguration>()) {
        throw VacancyFailure.generation;
      }
      final search = (searchResult as Success<SearchConfiguration>).value;
      if (_disposed || generation != _generation) return;
      session = _sessionFactory.create(
        ChatSessionRequest(
          settings: config,
          systemPrompt: instruction,
          context: const NewTopicCreationContext(),
          searchConfiguration: search,
        ),
      );
      _activeSession = session;
      final parsed = await _generateQuestions(session, text.trim());
      if (_disposed || generation != _generation) return;
      if (parsed == null) throw VacancyFailure.invalidReply;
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
    } catch (error) {
      if (!_disposed && generation == _generation) {
        emit(
          state.copyWith(
            phase: VacancyPhase.idle,
            error: error is VacancyFailure ? error : VacancyFailure.generation,
          ),
        );
      }
    } finally {
      if (identical(session, _activeSession)) {
        session?.dispose();
        _activeSession = null;
      }
    }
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

  Future<bool> save({
    String? topicId,
    String? title,
    String description = '',
  }) async {
    if (state.phase != VacancyPhase.preview ||
        state.questions.isEmpty ||
        state.questions.any((q) => q.$1.isEmpty || q.$2.isEmpty) ||
        (topicId == null && (title?.trim().isEmpty ?? true))) {
      return false;
    }
    final questions = state.questions;
    emit(state.copyWith(phase: VacancyPhase.saving, error: null));
    try {
      final saved = topicId != null
          ? (await catalogEditor.appendQuestions(topicId, questions)).isSuccess
          : (await catalogEditor.createTopic(
              title!.trim(),
              description.trim(),
              questions,
            )).isSuccess;
      if (!saved) {
        if (!_disposed) {
          emit(
            state.copyWith(
              phase: VacancyPhase.preview,
              error: VacancyFailure.save,
            ),
          );
        }
        return false;
      }
      if (!_disposed) emit(const VacancyState());
      return true;
    } catch (_) {
      if (!_disposed) {
        emit(
          state.copyWith(
            phase: VacancyPhase.preview,
            error: VacancyFailure.save,
          ),
        );
      }
      return false;
    }
  }

  @override
  Future<void> close() {
    _disposed = true;
    _generation++;
    _activeSession?.dispose();
    _activeSession = null;
    return super.close();
  }
}
