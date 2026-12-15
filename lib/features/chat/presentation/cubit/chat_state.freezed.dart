// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ChatState {

 ChatPhase get phase; bool get configured; bool get historyLoadFailed; bool get persistenceError; bool get streaming; bool get draftSaving; List<ChatMessage> get messages; String? get settingsError; TopicDraft? get draft; AnswerUpdate? get answerUpdate;
/// Create a copy of ChatState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatStateCopyWith<ChatState> get copyWith => _$ChatStateCopyWithImpl<ChatState>(this as ChatState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ChatState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatState&&(identical(other.phase, _this.phase) || other.phase == _this.phase)&&(identical(other.configured, _this.configured) || other.configured == _this.configured)&&(identical(other.historyLoadFailed, _this.historyLoadFailed) || other.historyLoadFailed == _this.historyLoadFailed)&&(identical(other.persistenceError, _this.persistenceError) || other.persistenceError == _this.persistenceError)&&(identical(other.streaming, _this.streaming) || other.streaming == _this.streaming)&&(identical(other.draftSaving, _this.draftSaving) || other.draftSaving == _this.draftSaving)&&const DeepCollectionEquality().equals(other.messages, _this.messages)&&(identical(other.settingsError, _this.settingsError) || other.settingsError == _this.settingsError)&&(identical(other.draft, _this.draft) || other.draft == _this.draft)&&(identical(other.answerUpdate, _this.answerUpdate) || other.answerUpdate == _this.answerUpdate));
}


@override
int get hashCode {
  final _this = this as ChatState;
  return Object.hash(runtimeType,_this.phase,_this.configured,_this.historyLoadFailed,_this.persistenceError,_this.streaming,_this.draftSaving,const DeepCollectionEquality().hash(_this.messages),_this.settingsError,_this.draft,_this.answerUpdate);
}



}

/// @nodoc
abstract mixin class $ChatStateCopyWith<$Res>  {
  factory $ChatStateCopyWith(ChatState value, $Res Function(ChatState) _then) = _$ChatStateCopyWithImpl;
@useResult
$Res call({
 ChatPhase phase, bool configured, bool historyLoadFailed, bool persistenceError, bool streaming, bool draftSaving, List<ChatMessage> messages, String? settingsError, TopicDraft? draft, AnswerUpdate? answerUpdate
});




}
/// @nodoc
class _$ChatStateCopyWithImpl<$Res>
    implements $ChatStateCopyWith<$Res> {
  _$ChatStateCopyWithImpl(this._self, this._then);

  final ChatState _self;
  final $Res Function(ChatState) _then;

/// Create a copy of ChatState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? phase = null,Object? configured = null,Object? historyLoadFailed = null,Object? persistenceError = null,Object? streaming = null,Object? draftSaving = null,Object? messages = null,Object? settingsError = freezed,Object? draft = freezed,Object? answerUpdate = freezed,}) {
  return _then(ChatState(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as ChatPhase,configured: null == configured ? _self.configured : configured // ignore: cast_nullable_to_non_nullable
as bool,historyLoadFailed: null == historyLoadFailed ? _self.historyLoadFailed : historyLoadFailed // ignore: cast_nullable_to_non_nullable
as bool,persistenceError: null == persistenceError ? _self.persistenceError : persistenceError // ignore: cast_nullable_to_non_nullable
as bool,streaming: null == streaming ? _self.streaming : streaming // ignore: cast_nullable_to_non_nullable
as bool,draftSaving: null == draftSaving ? _self.draftSaving : draftSaving // ignore: cast_nullable_to_non_nullable
as bool,messages: null == messages ? _self.messages : messages // ignore: cast_nullable_to_non_nullable
as List<ChatMessage>,settingsError: freezed == settingsError ? _self.settingsError : settingsError // ignore: cast_nullable_to_non_nullable
as String?,draft: freezed == draft ? _self.draft : draft // ignore: cast_nullable_to_non_nullable
as TopicDraft?,answerUpdate: freezed == answerUpdate ? _self.answerUpdate : answerUpdate // ignore: cast_nullable_to_non_nullable
as AnswerUpdate?,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatState].
extension ChatStatePatterns on ChatState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatState value)  $default,){
final _that = this;
switch (_that) {
case _ChatState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatState value)?  $default,){
final _that = this;
switch (_that) {
case _ChatState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ChatPhase phase,  bool configured,  bool historyLoadFailed,  bool persistenceError,  bool streaming,  bool draftSaving,  List<ChatMessage> messages,  String? settingsError,  TopicDraft? draft,  AnswerUpdate? answerUpdate)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatState() when $default != null:
return $default(_that.phase,_that.configured,_that.historyLoadFailed,_that.persistenceError,_that.streaming,_that.draftSaving,_that.messages,_that.settingsError,_that.draft,_that.answerUpdate);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ChatPhase phase,  bool configured,  bool historyLoadFailed,  bool persistenceError,  bool streaming,  bool draftSaving,  List<ChatMessage> messages,  String? settingsError,  TopicDraft? draft,  AnswerUpdate? answerUpdate)  $default,) {final _that = this;
switch (_that) {
case _ChatState():
return $default(_that.phase,_that.configured,_that.historyLoadFailed,_that.persistenceError,_that.streaming,_that.draftSaving,_that.messages,_that.settingsError,_that.draft,_that.answerUpdate);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ChatPhase phase,  bool configured,  bool historyLoadFailed,  bool persistenceError,  bool streaming,  bool draftSaving,  List<ChatMessage> messages,  String? settingsError,  TopicDraft? draft,  AnswerUpdate? answerUpdate)?  $default,) {final _that = this;
switch (_that) {
case _ChatState() when $default != null:
return $default(_that.phase,_that.configured,_that.historyLoadFailed,_that.persistenceError,_that.streaming,_that.draftSaving,_that.messages,_that.settingsError,_that.draft,_that.answerUpdate);case _:
  return null;

}
}

}

/// @nodoc


class _ChatState implements ChatState {
  const _ChatState({this.phase = ChatPhase.loading, this.configured = false, this.historyLoadFailed = false, this.persistenceError = false, this.streaming = false, this.draftSaving = false,  List<ChatMessage> messages = const <ChatMessage>[], this.settingsError, this.draft, this.answerUpdate}): _messages = messages;
  

@override@JsonKey() final  ChatPhase phase;
@override@JsonKey() final  bool configured;
@override@JsonKey() final  bool historyLoadFailed;
@override@JsonKey() final  bool persistenceError;
@override@JsonKey() final  bool streaming;
@override@JsonKey() final  bool draftSaving;
 final  List<ChatMessage> _messages;
@override@JsonKey() List<ChatMessage> get messages {
  if (_messages is EqualUnmodifiableListView) return _messages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_messages);
}

@override final  String? settingsError;
@override final  TopicDraft? draft;
@override final  AnswerUpdate? answerUpdate;

/// Create a copy of ChatState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatStateCopyWith<_ChatState> get copyWith => __$ChatStateCopyWithImpl<_ChatState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatState&&(identical(other.phase, phase) || other.phase == phase)&&(identical(other.configured, configured) || other.configured == configured)&&(identical(other.historyLoadFailed, historyLoadFailed) || other.historyLoadFailed == historyLoadFailed)&&(identical(other.persistenceError, persistenceError) || other.persistenceError == persistenceError)&&(identical(other.streaming, streaming) || other.streaming == streaming)&&(identical(other.draftSaving, draftSaving) || other.draftSaving == draftSaving)&&const DeepCollectionEquality().equals(other.messages, _messages)&&(identical(other.settingsError, settingsError) || other.settingsError == settingsError)&&(identical(other.draft, draft) || other.draft == draft)&&(identical(other.answerUpdate, answerUpdate) || other.answerUpdate == answerUpdate));
}


@override
int get hashCode {
    return Object.hash(runtimeType,phase,configured,historyLoadFailed,persistenceError,streaming,draftSaving,const DeepCollectionEquality().hash(_messages),settingsError,draft,answerUpdate);
}



}

/// @nodoc
abstract mixin class _$ChatStateCopyWith<$Res> implements $ChatStateCopyWith<$Res> {
  factory _$ChatStateCopyWith(_ChatState value, $Res Function(_ChatState) _then) = __$ChatStateCopyWithImpl;
@override @useResult
$Res call({
 ChatPhase phase, bool configured, bool historyLoadFailed, bool persistenceError, bool streaming, bool draftSaving, List<ChatMessage> messages, String? settingsError, TopicDraft? draft, AnswerUpdate? answerUpdate
});




}
/// @nodoc
class __$ChatStateCopyWithImpl<$Res>
    implements _$ChatStateCopyWith<$Res> {
  __$ChatStateCopyWithImpl(this._self, this._then);

  final _ChatState _self;
  final $Res Function(_ChatState) _then;

/// Create a copy of ChatState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? phase = null,Object? configured = null,Object? historyLoadFailed = null,Object? persistenceError = null,Object? streaming = null,Object? draftSaving = null,Object? messages = null,Object? settingsError = freezed,Object? draft = freezed,Object? answerUpdate = freezed,}) {
  return _then(_ChatState(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as ChatPhase,configured: null == configured ? _self.configured : configured // ignore: cast_nullable_to_non_nullable
as bool,historyLoadFailed: null == historyLoadFailed ? _self.historyLoadFailed : historyLoadFailed // ignore: cast_nullable_to_non_nullable
as bool,persistenceError: null == persistenceError ? _self.persistenceError : persistenceError // ignore: cast_nullable_to_non_nullable
as bool,streaming: null == streaming ? _self.streaming : streaming // ignore: cast_nullable_to_non_nullable
as bool,draftSaving: null == draftSaving ? _self.draftSaving : draftSaving // ignore: cast_nullable_to_non_nullable
as bool,messages: null == messages ? _self._messages : messages // ignore: cast_nullable_to_non_nullable
as List<ChatMessage>,settingsError: freezed == settingsError ? _self.settingsError : settingsError // ignore: cast_nullable_to_non_nullable
as String?,draft: freezed == draft ? _self.draft : draft // ignore: cast_nullable_to_non_nullable
as TopicDraft?,answerUpdate: freezed == answerUpdate ? _self.answerUpdate : answerUpdate // ignore: cast_nullable_to_non_nullable
as AnswerUpdate?,
  ));
}


}

// dart format on
