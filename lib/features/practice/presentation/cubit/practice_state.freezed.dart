// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'practice_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PracticeState {

 int get index; PracticeStage get stage; bool get knewAnswer; bool get saving; int get points;
/// Create a copy of PracticeState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PracticeStateCopyWith<PracticeState> get copyWith => _$PracticeStateCopyWithImpl<PracticeState>(this as PracticeState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PracticeState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PracticeState&&(identical(other.index, _this.index) || other.index == _this.index)&&(identical(other.stage, _this.stage) || other.stage == _this.stage)&&(identical(other.knewAnswer, _this.knewAnswer) || other.knewAnswer == _this.knewAnswer)&&(identical(other.saving, _this.saving) || other.saving == _this.saving)&&(identical(other.points, _this.points) || other.points == _this.points));
}


@override
int get hashCode {
  final _this = this as PracticeState;
  return Object.hash(runtimeType,_this.index,_this.stage,_this.knewAnswer,_this.saving,_this.points);
}

@override
String toString() {
  final _this = this as PracticeState;
  return 'PracticeState(index: ${_this.index}, stage: ${_this.stage}, knewAnswer: ${_this.knewAnswer}, saving: ${_this.saving}, points: ${_this.points})';
}


}

/// @nodoc
abstract mixin class $PracticeStateCopyWith<$Res>  {
  factory $PracticeStateCopyWith(PracticeState value, $Res Function(PracticeState) _then) = _$PracticeStateCopyWithImpl;
@useResult
$Res call({
 int index, PracticeStage stage, bool knewAnswer, bool saving, int points
});




}
/// @nodoc
class _$PracticeStateCopyWithImpl<$Res>
    implements $PracticeStateCopyWith<$Res> {
  _$PracticeStateCopyWithImpl(this._self, this._then);

  final PracticeState _self;
  final $Res Function(PracticeState) _then;

/// Create a copy of PracticeState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? index = null,Object? stage = null,Object? knewAnswer = null,Object? saving = null,Object? points = null,}) {
  return _then(PracticeState(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as PracticeStage,knewAnswer: null == knewAnswer ? _self.knewAnswer : knewAnswer // ignore: cast_nullable_to_non_nullable
as bool,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,points: null == points ? _self.points : points // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [PracticeState].
extension PracticeStatePatterns on PracticeState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PracticeState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PracticeState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PracticeState value)  $default,){
final _that = this;
switch (_that) {
case _PracticeState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PracticeState value)?  $default,){
final _that = this;
switch (_that) {
case _PracticeState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int index,  PracticeStage stage,  bool knewAnswer,  bool saving,  int points)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PracticeState() when $default != null:
return $default(_that.index,_that.stage,_that.knewAnswer,_that.saving,_that.points);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int index,  PracticeStage stage,  bool knewAnswer,  bool saving,  int points)  $default,) {final _that = this;
switch (_that) {
case _PracticeState():
return $default(_that.index,_that.stage,_that.knewAnswer,_that.saving,_that.points);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int index,  PracticeStage stage,  bool knewAnswer,  bool saving,  int points)?  $default,) {final _that = this;
switch (_that) {
case _PracticeState() when $default != null:
return $default(_that.index,_that.stage,_that.knewAnswer,_that.saving,_that.points);case _:
  return null;

}
}

}

/// @nodoc


class _PracticeState implements PracticeState {
  const _PracticeState({this.index = 0, this.stage = PracticeStage.answer, this.knewAnswer = false, this.saving = false, this.points = 0});
  

@override@JsonKey() final  int index;
@override@JsonKey() final  PracticeStage stage;
@override@JsonKey() final  bool knewAnswer;
@override@JsonKey() final  bool saving;
@override@JsonKey() final  int points;

/// Create a copy of PracticeState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PracticeStateCopyWith<_PracticeState> get copyWith => __$PracticeStateCopyWithImpl<_PracticeState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PracticeState&&(identical(other.index, index) || other.index == index)&&(identical(other.stage, stage) || other.stage == stage)&&(identical(other.knewAnswer, knewAnswer) || other.knewAnswer == knewAnswer)&&(identical(other.saving, saving) || other.saving == saving)&&(identical(other.points, points) || other.points == points));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,stage,knewAnswer,saving,points);
}

@override
String toString() {
    return 'PracticeState(index: $index, stage: $stage, knewAnswer: $knewAnswer, saving: $saving, points: $points)';
}


}

/// @nodoc
abstract mixin class _$PracticeStateCopyWith<$Res> implements $PracticeStateCopyWith<$Res> {
  factory _$PracticeStateCopyWith(_PracticeState value, $Res Function(_PracticeState) _then) = __$PracticeStateCopyWithImpl;
@override @useResult
$Res call({
 int index, PracticeStage stage, bool knewAnswer, bool saving, int points
});




}
/// @nodoc
class __$PracticeStateCopyWithImpl<$Res>
    implements _$PracticeStateCopyWith<$Res> {
  __$PracticeStateCopyWithImpl(this._self, this._then);

  final _PracticeState _self;
  final $Res Function(_PracticeState) _then;

/// Create a copy of PracticeState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? index = null,Object? stage = null,Object? knewAnswer = null,Object? saving = null,Object? points = null,}) {
  return _then(_PracticeState(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as PracticeStage,knewAnswer: null == knewAnswer ? _self.knewAnswer : knewAnswer // ignore: cast_nullable_to_non_nullable
as bool,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,points: null == points ? _self.points : points // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
