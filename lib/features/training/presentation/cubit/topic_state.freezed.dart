// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'topic_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$TopicState {

 InterviewTopic? get topic; TrainingProgress get progress; bool get resettingProgress; bool get resetFailed;
/// Create a copy of TopicState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TopicStateCopyWith<TopicState> get copyWith => _$TopicStateCopyWithImpl<TopicState>(this as TopicState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TopicState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TopicState&&(identical(other.topic, _this.topic) || other.topic == _this.topic)&&(identical(other.progress, _this.progress) || other.progress == _this.progress)&&(identical(other.resettingProgress, _this.resettingProgress) || other.resettingProgress == _this.resettingProgress)&&(identical(other.resetFailed, _this.resetFailed) || other.resetFailed == _this.resetFailed));
}


@override
int get hashCode {
  final _this = this as TopicState;
  return Object.hash(runtimeType,_this.topic,_this.progress,_this.resettingProgress,_this.resetFailed);
}

@override
String toString() {
  final _this = this as TopicState;
  return 'TopicState(topic: ${_this.topic}, progress: ${_this.progress}, resettingProgress: ${_this.resettingProgress}, resetFailed: ${_this.resetFailed})';
}


}

/// @nodoc
abstract mixin class $TopicStateCopyWith<$Res>  {
  factory $TopicStateCopyWith(TopicState value, $Res Function(TopicState) _then) = _$TopicStateCopyWithImpl;
@useResult
$Res call({
 InterviewTopic? topic, TrainingProgress progress, bool resettingProgress, bool resetFailed
});




}
/// @nodoc
class _$TopicStateCopyWithImpl<$Res>
    implements $TopicStateCopyWith<$Res> {
  _$TopicStateCopyWithImpl(this._self, this._then);

  final TopicState _self;
  final $Res Function(TopicState) _then;

/// Create a copy of TopicState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? topic = freezed,Object? progress = null,Object? resettingProgress = null,Object? resetFailed = null,}) {
  return _then(TopicState(
topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as InterviewTopic?,progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as TrainingProgress,resettingProgress: null == resettingProgress ? _self.resettingProgress : resettingProgress // ignore: cast_nullable_to_non_nullable
as bool,resetFailed: null == resetFailed ? _self.resetFailed : resetFailed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [TopicState].
extension TopicStatePatterns on TopicState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TopicState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TopicState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TopicState value)  $default,){
final _that = this;
switch (_that) {
case _TopicState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TopicState value)?  $default,){
final _that = this;
switch (_that) {
case _TopicState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( InterviewTopic? topic,  TrainingProgress progress,  bool resettingProgress,  bool resetFailed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TopicState() when $default != null:
return $default(_that.topic,_that.progress,_that.resettingProgress,_that.resetFailed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( InterviewTopic? topic,  TrainingProgress progress,  bool resettingProgress,  bool resetFailed)  $default,) {final _that = this;
switch (_that) {
case _TopicState():
return $default(_that.topic,_that.progress,_that.resettingProgress,_that.resetFailed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( InterviewTopic? topic,  TrainingProgress progress,  bool resettingProgress,  bool resetFailed)?  $default,) {final _that = this;
switch (_that) {
case _TopicState() when $default != null:
return $default(_that.topic,_that.progress,_that.resettingProgress,_that.resetFailed);case _:
  return null;

}
}

}

/// @nodoc


class _TopicState implements TopicState {
  const _TopicState({this.topic, this.progress = TrainingProgress.empty, this.resettingProgress = false, this.resetFailed = false});
  

@override final  InterviewTopic? topic;
@override@JsonKey() final  TrainingProgress progress;
@override@JsonKey() final  bool resettingProgress;
@override@JsonKey() final  bool resetFailed;

/// Create a copy of TopicState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TopicStateCopyWith<_TopicState> get copyWith => __$TopicStateCopyWithImpl<_TopicState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TopicState&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.progress, progress) || other.progress == progress)&&(identical(other.resettingProgress, resettingProgress) || other.resettingProgress == resettingProgress)&&(identical(other.resetFailed, resetFailed) || other.resetFailed == resetFailed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,progress,resettingProgress,resetFailed);
}

@override
String toString() {
    return 'TopicState(topic: $topic, progress: $progress, resettingProgress: $resettingProgress, resetFailed: $resetFailed)';
}


}

/// @nodoc
abstract mixin class _$TopicStateCopyWith<$Res> implements $TopicStateCopyWith<$Res> {
  factory _$TopicStateCopyWith(_TopicState value, $Res Function(_TopicState) _then) = __$TopicStateCopyWithImpl;
@override @useResult
$Res call({
 InterviewTopic? topic, TrainingProgress progress, bool resettingProgress, bool resetFailed
});




}
/// @nodoc
class __$TopicStateCopyWithImpl<$Res>
    implements _$TopicStateCopyWith<$Res> {
  __$TopicStateCopyWithImpl(this._self, this._then);

  final _TopicState _self;
  final $Res Function(_TopicState) _then;

/// Create a copy of TopicState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? topic = freezed,Object? progress = null,Object? resettingProgress = null,Object? resetFailed = null,}) {
  return _then(_TopicState(
topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as InterviewTopic?,progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as TrainingProgress,resettingProgress: null == resettingProgress ? _self.resettingProgress : resettingProgress // ignore: cast_nullable_to_non_nullable
as bool,resetFailed: null == resetFailed ? _self.resetFailed : resetFailed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
