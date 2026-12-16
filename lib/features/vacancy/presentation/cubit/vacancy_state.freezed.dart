// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'vacancy_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$VacancyState {

 VacancyPhase get phase; List<(String, String,)> get questions; List<InterviewTopic> get topics; String get selectedTopicId; TopicDraft? get draft; VacancyFailure? get error;
/// Create a copy of VacancyState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VacancyStateCopyWith<VacancyState> get copyWith => _$VacancyStateCopyWithImpl<VacancyState>(this as VacancyState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as VacancyState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VacancyState&&(identical(other.phase, _this.phase) || other.phase == _this.phase)&&const DeepCollectionEquality().equals(other.questions, _this.questions)&&const DeepCollectionEquality().equals(other.topics, _this.topics)&&(identical(other.selectedTopicId, _this.selectedTopicId) || other.selectedTopicId == _this.selectedTopicId)&&(identical(other.draft, _this.draft) || other.draft == _this.draft)&&(identical(other.error, _this.error) || other.error == _this.error));
}


@override
int get hashCode {
  final _this = this as VacancyState;
  return Object.hash(runtimeType,_this.phase,const DeepCollectionEquality().hash(_this.questions),const DeepCollectionEquality().hash(_this.topics),_this.selectedTopicId,_this.draft,_this.error);
}

@override
String toString() {
  final _this = this as VacancyState;
  return 'VacancyState(phase: ${_this.phase}, questions: ${_this.questions}, topics: ${_this.topics}, selectedTopicId: ${_this.selectedTopicId}, draft: ${_this.draft}, error: ${_this.error})';
}


}

/// @nodoc
abstract mixin class $VacancyStateCopyWith<$Res>  {
  factory $VacancyStateCopyWith(VacancyState value, $Res Function(VacancyState) _then) = _$VacancyStateCopyWithImpl;
@useResult
$Res call({
 VacancyPhase phase, List<(String, String,)> questions, List<InterviewTopic> topics, String selectedTopicId, TopicDraft? draft, VacancyFailure? error
});




}
/// @nodoc
class _$VacancyStateCopyWithImpl<$Res>
    implements $VacancyStateCopyWith<$Res> {
  _$VacancyStateCopyWithImpl(this._self, this._then);

  final VacancyState _self;
  final $Res Function(VacancyState) _then;

/// Create a copy of VacancyState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? phase = null,Object? questions = null,Object? topics = null,Object? selectedTopicId = null,Object? draft = freezed,Object? error = freezed,}) {
  return _then(VacancyState(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as VacancyPhase,questions: null == questions ? _self.questions : questions // ignore: cast_nullable_to_non_nullable
as List<(String, String,)>,topics: null == topics ? _self.topics : topics // ignore: cast_nullable_to_non_nullable
as List<InterviewTopic>,selectedTopicId: null == selectedTopicId ? _self.selectedTopicId : selectedTopicId // ignore: cast_nullable_to_non_nullable
as String,draft: freezed == draft ? _self.draft : draft // ignore: cast_nullable_to_non_nullable
as TopicDraft?,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as VacancyFailure?,
  ));
}

}


/// Adds pattern-matching-related methods to [VacancyState].
extension VacancyStatePatterns on VacancyState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VacancyState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VacancyState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VacancyState value)  $default,){
final _that = this;
switch (_that) {
case _VacancyState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VacancyState value)?  $default,){
final _that = this;
switch (_that) {
case _VacancyState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( VacancyPhase phase,  List<(String, String,)> questions,  List<InterviewTopic> topics,  String selectedTopicId,  TopicDraft? draft,  VacancyFailure? error)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VacancyState() when $default != null:
return $default(_that.phase,_that.questions,_that.topics,_that.selectedTopicId,_that.draft,_that.error);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( VacancyPhase phase,  List<(String, String,)> questions,  List<InterviewTopic> topics,  String selectedTopicId,  TopicDraft? draft,  VacancyFailure? error)  $default,) {final _that = this;
switch (_that) {
case _VacancyState():
return $default(_that.phase,_that.questions,_that.topics,_that.selectedTopicId,_that.draft,_that.error);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( VacancyPhase phase,  List<(String, String,)> questions,  List<InterviewTopic> topics,  String selectedTopicId,  TopicDraft? draft,  VacancyFailure? error)?  $default,) {final _that = this;
switch (_that) {
case _VacancyState() when $default != null:
return $default(_that.phase,_that.questions,_that.topics,_that.selectedTopicId,_that.draft,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class _VacancyState implements VacancyState {
  const _VacancyState({this.phase = VacancyPhase.idle,  List<(String, String,)> questions = const <(String prompt, String answer)>[],  List<InterviewTopic> topics = const <InterviewTopic>[], this.selectedTopicId = '', this.draft, this.error}): _questions = questions,_topics = topics;
  

@override@JsonKey() final  VacancyPhase phase;
 final  List<(String, String,)> _questions;
@override@JsonKey() List<(String, String,)> get questions {
  if (_questions is EqualUnmodifiableListView) return _questions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_questions);
}

 final  List<InterviewTopic> _topics;
@override@JsonKey() List<InterviewTopic> get topics {
  if (_topics is EqualUnmodifiableListView) return _topics;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_topics);
}

@override@JsonKey() final  String selectedTopicId;
@override final  TopicDraft? draft;
@override final  VacancyFailure? error;

/// Create a copy of VacancyState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VacancyStateCopyWith<_VacancyState> get copyWith => __$VacancyStateCopyWithImpl<_VacancyState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VacancyState&&(identical(other.phase, phase) || other.phase == phase)&&const DeepCollectionEquality().equals(other.questions, _questions)&&const DeepCollectionEquality().equals(other.topics, _topics)&&(identical(other.selectedTopicId, selectedTopicId) || other.selectedTopicId == selectedTopicId)&&(identical(other.draft, draft) || other.draft == draft)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,phase,const DeepCollectionEquality().hash(_questions),const DeepCollectionEquality().hash(_topics),selectedTopicId,draft,error);
}

@override
String toString() {
    return 'VacancyState(phase: $phase, questions: $questions, topics: $topics, selectedTopicId: $selectedTopicId, draft: $draft, error: $error)';
}


}

/// @nodoc
abstract mixin class _$VacancyStateCopyWith<$Res> implements $VacancyStateCopyWith<$Res> {
  factory _$VacancyStateCopyWith(_VacancyState value, $Res Function(_VacancyState) _then) = __$VacancyStateCopyWithImpl;
@override @useResult
$Res call({
 VacancyPhase phase, List<(String, String,)> questions, List<InterviewTopic> topics, String selectedTopicId, TopicDraft? draft, VacancyFailure? error
});




}
/// @nodoc
class __$VacancyStateCopyWithImpl<$Res>
    implements _$VacancyStateCopyWith<$Res> {
  __$VacancyStateCopyWithImpl(this._self, this._then);

  final _VacancyState _self;
  final $Res Function(_VacancyState) _then;

/// Create a copy of VacancyState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? phase = null,Object? questions = null,Object? topics = null,Object? selectedTopicId = null,Object? draft = freezed,Object? error = freezed,}) {
  return _then(_VacancyState(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as VacancyPhase,questions: null == questions ? _self._questions : questions // ignore: cast_nullable_to_non_nullable
as List<(String, String,)>,topics: null == topics ? _self._topics : topics // ignore: cast_nullable_to_non_nullable
as List<InterviewTopic>,selectedTopicId: null == selectedTopicId ? _self.selectedTopicId : selectedTopicId // ignore: cast_nullable_to_non_nullable
as String,draft: freezed == draft ? _self.draft : draft // ignore: cast_nullable_to_non_nullable
as TopicDraft?,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as VacancyFailure?,
  ));
}


}

// dart format on
