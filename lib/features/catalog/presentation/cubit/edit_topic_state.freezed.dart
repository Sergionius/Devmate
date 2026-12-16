// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'edit_topic_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$EditTopicState {

 InterviewTopic? get topic; EditTopicOperation? get activeOperation; EditTopicIssue? get issue;
/// Create a copy of EditTopicState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditTopicStateCopyWith<EditTopicState> get copyWith => _$EditTopicStateCopyWithImpl<EditTopicState>(this as EditTopicState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as EditTopicState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditTopicState&&(identical(other.topic, _this.topic) || other.topic == _this.topic)&&(identical(other.activeOperation, _this.activeOperation) || other.activeOperation == _this.activeOperation)&&(identical(other.issue, _this.issue) || other.issue == _this.issue));
}


@override
int get hashCode {
  final _this = this as EditTopicState;
  return Object.hash(runtimeType,_this.topic,_this.activeOperation,_this.issue);
}

@override
String toString() {
  final _this = this as EditTopicState;
  return 'EditTopicState(topic: ${_this.topic}, activeOperation: ${_this.activeOperation}, issue: ${_this.issue})';
}


}

/// @nodoc
abstract mixin class $EditTopicStateCopyWith<$Res>  {
  factory $EditTopicStateCopyWith(EditTopicState value, $Res Function(EditTopicState) _then) = _$EditTopicStateCopyWithImpl;
@useResult
$Res call({
 InterviewTopic? topic, EditTopicOperation? activeOperation, EditTopicIssue? issue
});




}
/// @nodoc
class _$EditTopicStateCopyWithImpl<$Res>
    implements $EditTopicStateCopyWith<$Res> {
  _$EditTopicStateCopyWithImpl(this._self, this._then);

  final EditTopicState _self;
  final $Res Function(EditTopicState) _then;

/// Create a copy of EditTopicState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? topic = freezed,Object? activeOperation = freezed,Object? issue = freezed,}) {
  return _then(EditTopicState(
topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as InterviewTopic?,activeOperation: freezed == activeOperation ? _self.activeOperation : activeOperation // ignore: cast_nullable_to_non_nullable
as EditTopicOperation?,issue: freezed == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as EditTopicIssue?,
  ));
}

}


/// Adds pattern-matching-related methods to [EditTopicState].
extension EditTopicStatePatterns on EditTopicState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EditTopicState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EditTopicState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EditTopicState value)  $default,){
final _that = this;
switch (_that) {
case _EditTopicState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EditTopicState value)?  $default,){
final _that = this;
switch (_that) {
case _EditTopicState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( InterviewTopic? topic,  EditTopicOperation? activeOperation,  EditTopicIssue? issue)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EditTopicState() when $default != null:
return $default(_that.topic,_that.activeOperation,_that.issue);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( InterviewTopic? topic,  EditTopicOperation? activeOperation,  EditTopicIssue? issue)  $default,) {final _that = this;
switch (_that) {
case _EditTopicState():
return $default(_that.topic,_that.activeOperation,_that.issue);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( InterviewTopic? topic,  EditTopicOperation? activeOperation,  EditTopicIssue? issue)?  $default,) {final _that = this;
switch (_that) {
case _EditTopicState() when $default != null:
return $default(_that.topic,_that.activeOperation,_that.issue);case _:
  return null;

}
}

}

/// @nodoc


class _EditTopicState extends EditTopicState {
  const _EditTopicState({this.topic, this.activeOperation, this.issue}): super._();
  

@override final  InterviewTopic? topic;
@override final  EditTopicOperation? activeOperation;
@override final  EditTopicIssue? issue;

/// Create a copy of EditTopicState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EditTopicStateCopyWith<_EditTopicState> get copyWith => __$EditTopicStateCopyWithImpl<_EditTopicState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EditTopicState&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.activeOperation, activeOperation) || other.activeOperation == activeOperation)&&(identical(other.issue, issue) || other.issue == issue));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,activeOperation,issue);
}

@override
String toString() {
    return 'EditTopicState(topic: $topic, activeOperation: $activeOperation, issue: $issue)';
}


}

/// @nodoc
abstract mixin class _$EditTopicStateCopyWith<$Res> implements $EditTopicStateCopyWith<$Res> {
  factory _$EditTopicStateCopyWith(_EditTopicState value, $Res Function(_EditTopicState) _then) = __$EditTopicStateCopyWithImpl;
@override @useResult
$Res call({
 InterviewTopic? topic, EditTopicOperation? activeOperation, EditTopicIssue? issue
});




}
/// @nodoc
class __$EditTopicStateCopyWithImpl<$Res>
    implements _$EditTopicStateCopyWith<$Res> {
  __$EditTopicStateCopyWithImpl(this._self, this._then);

  final _EditTopicState _self;
  final $Res Function(_EditTopicState) _then;

/// Create a copy of EditTopicState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? topic = freezed,Object? activeOperation = freezed,Object? issue = freezed,}) {
  return _then(_EditTopicState(
topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as InterviewTopic?,activeOperation: freezed == activeOperation ? _self.activeOperation : activeOperation // ignore: cast_nullable_to_non_nullable
as EditTopicOperation?,issue: freezed == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as EditTopicIssue?,
  ));
}


}

// dart format on
