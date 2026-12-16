// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_history_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ChatHistoryState {

 bool get loading; bool get busy; bool get readError; bool get writeError; List<ChatSummary> get chats;
/// Create a copy of ChatHistoryState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatHistoryStateCopyWith<ChatHistoryState> get copyWith => _$ChatHistoryStateCopyWithImpl<ChatHistoryState>(this as ChatHistoryState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ChatHistoryState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatHistoryState&&(identical(other.loading, _this.loading) || other.loading == _this.loading)&&(identical(other.busy, _this.busy) || other.busy == _this.busy)&&(identical(other.readError, _this.readError) || other.readError == _this.readError)&&(identical(other.writeError, _this.writeError) || other.writeError == _this.writeError)&&const DeepCollectionEquality().equals(other.chats, _this.chats));
}


@override
int get hashCode {
  final _this = this as ChatHistoryState;
  return Object.hash(runtimeType,_this.loading,_this.busy,_this.readError,_this.writeError,const DeepCollectionEquality().hash(_this.chats));
}

@override
String toString() {
  final _this = this as ChatHistoryState;
  return 'ChatHistoryState(loading: ${_this.loading}, busy: ${_this.busy}, readError: ${_this.readError}, writeError: ${_this.writeError}, chats: ${_this.chats})';
}


}

/// @nodoc
abstract mixin class $ChatHistoryStateCopyWith<$Res>  {
  factory $ChatHistoryStateCopyWith(ChatHistoryState value, $Res Function(ChatHistoryState) _then) = _$ChatHistoryStateCopyWithImpl;
@useResult
$Res call({
 bool loading, bool busy, bool readError, bool writeError, List<ChatSummary> chats
});




}
/// @nodoc
class _$ChatHistoryStateCopyWithImpl<$Res>
    implements $ChatHistoryStateCopyWith<$Res> {
  _$ChatHistoryStateCopyWithImpl(this._self, this._then);

  final ChatHistoryState _self;
  final $Res Function(ChatHistoryState) _then;

/// Create a copy of ChatHistoryState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? loading = null,Object? busy = null,Object? readError = null,Object? writeError = null,Object? chats = null,}) {
  return _then(ChatHistoryState(
loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,readError: null == readError ? _self.readError : readError // ignore: cast_nullable_to_non_nullable
as bool,writeError: null == writeError ? _self.writeError : writeError // ignore: cast_nullable_to_non_nullable
as bool,chats: null == chats ? _self.chats : chats // ignore: cast_nullable_to_non_nullable
as List<ChatSummary>,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatHistoryState].
extension ChatHistoryStatePatterns on ChatHistoryState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatHistoryState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatHistoryState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatHistoryState value)  $default,){
final _that = this;
switch (_that) {
case _ChatHistoryState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatHistoryState value)?  $default,){
final _that = this;
switch (_that) {
case _ChatHistoryState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool loading,  bool busy,  bool readError,  bool writeError,  List<ChatSummary> chats)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatHistoryState() when $default != null:
return $default(_that.loading,_that.busy,_that.readError,_that.writeError,_that.chats);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool loading,  bool busy,  bool readError,  bool writeError,  List<ChatSummary> chats)  $default,) {final _that = this;
switch (_that) {
case _ChatHistoryState():
return $default(_that.loading,_that.busy,_that.readError,_that.writeError,_that.chats);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool loading,  bool busy,  bool readError,  bool writeError,  List<ChatSummary> chats)?  $default,) {final _that = this;
switch (_that) {
case _ChatHistoryState() when $default != null:
return $default(_that.loading,_that.busy,_that.readError,_that.writeError,_that.chats);case _:
  return null;

}
}

}

/// @nodoc


class _ChatHistoryState implements ChatHistoryState {
  const _ChatHistoryState({this.loading = true, this.busy = false, this.readError = false, this.writeError = false,  List<ChatSummary> chats = const <ChatSummary>[]}): _chats = chats;
  

@override@JsonKey() final  bool loading;
@override@JsonKey() final  bool busy;
@override@JsonKey() final  bool readError;
@override@JsonKey() final  bool writeError;
 final  List<ChatSummary> _chats;
@override@JsonKey() List<ChatSummary> get chats {
  if (_chats is EqualUnmodifiableListView) return _chats;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_chats);
}


/// Create a copy of ChatHistoryState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatHistoryStateCopyWith<_ChatHistoryState> get copyWith => __$ChatHistoryStateCopyWithImpl<_ChatHistoryState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatHistoryState&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.busy, busy) || other.busy == busy)&&(identical(other.readError, readError) || other.readError == readError)&&(identical(other.writeError, writeError) || other.writeError == writeError)&&const DeepCollectionEquality().equals(other.chats, _chats));
}


@override
int get hashCode {
    return Object.hash(runtimeType,loading,busy,readError,writeError,const DeepCollectionEquality().hash(_chats));
}

@override
String toString() {
    return 'ChatHistoryState(loading: $loading, busy: $busy, readError: $readError, writeError: $writeError, chats: $chats)';
}


}

/// @nodoc
abstract mixin class _$ChatHistoryStateCopyWith<$Res> implements $ChatHistoryStateCopyWith<$Res> {
  factory _$ChatHistoryStateCopyWith(_ChatHistoryState value, $Res Function(_ChatHistoryState) _then) = __$ChatHistoryStateCopyWithImpl;
@override @useResult
$Res call({
 bool loading, bool busy, bool readError, bool writeError, List<ChatSummary> chats
});




}
/// @nodoc
class __$ChatHistoryStateCopyWithImpl<$Res>
    implements _$ChatHistoryStateCopyWith<$Res> {
  __$ChatHistoryStateCopyWithImpl(this._self, this._then);

  final _ChatHistoryState _self;
  final $Res Function(_ChatHistoryState) _then;

/// Create a copy of ChatHistoryState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? loading = null,Object? busy = null,Object? readError = null,Object? writeError = null,Object? chats = null,}) {
  return _then(_ChatHistoryState(
loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,readError: null == readError ? _self.readError : readError // ignore: cast_nullable_to_non_nullable
as bool,writeError: null == writeError ? _self.writeError : writeError // ignore: cast_nullable_to_non_nullable
as bool,chats: null == chats ? _self._chats : chats // ignore: cast_nullable_to_non_nullable
as List<ChatSummary>,
  ));
}


}

// dart format on
