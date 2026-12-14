// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'training_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$TrainingState {

 TrainingProgress get progress; bool get loading; bool get saving; TrainingError? get error;
/// Create a copy of TrainingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TrainingStateCopyWith<TrainingState> get copyWith => _$TrainingStateCopyWithImpl<TrainingState>(this as TrainingState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TrainingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TrainingState&&(identical(other.progress, _this.progress) || other.progress == _this.progress)&&(identical(other.loading, _this.loading) || other.loading == _this.loading)&&(identical(other.saving, _this.saving) || other.saving == _this.saving)&&(identical(other.error, _this.error) || other.error == _this.error));
}


@override
int get hashCode {
  final _this = this as TrainingState;
  return Object.hash(runtimeType,_this.progress,_this.loading,_this.saving,_this.error);
}

@override
String toString() {
  final _this = this as TrainingState;
  return 'TrainingState(progress: ${_this.progress}, loading: ${_this.loading}, saving: ${_this.saving}, error: ${_this.error})';
}


}

/// @nodoc
abstract mixin class $TrainingStateCopyWith<$Res>  {
  factory $TrainingStateCopyWith(TrainingState value, $Res Function(TrainingState) _then) = _$TrainingStateCopyWithImpl;
@useResult
$Res call({
 TrainingProgress progress, bool loading, bool saving, TrainingError? error
});




}
/// @nodoc
class _$TrainingStateCopyWithImpl<$Res>
    implements $TrainingStateCopyWith<$Res> {
  _$TrainingStateCopyWithImpl(this._self, this._then);

  final TrainingState _self;
  final $Res Function(TrainingState) _then;

/// Create a copy of TrainingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? progress = null,Object? loading = null,Object? saving = null,Object? error = freezed,}) {
  return _then(TrainingState(
progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as TrainingProgress,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as TrainingError?,
  ));
}

}


/// Adds pattern-matching-related methods to [TrainingState].
extension TrainingStatePatterns on TrainingState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TrainingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TrainingState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TrainingState value)  $default,){
final _that = this;
switch (_that) {
case _TrainingState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TrainingState value)?  $default,){
final _that = this;
switch (_that) {
case _TrainingState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( TrainingProgress progress,  bool loading,  bool saving,  TrainingError? error)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TrainingState() when $default != null:
return $default(_that.progress,_that.loading,_that.saving,_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( TrainingProgress progress,  bool loading,  bool saving,  TrainingError? error)  $default,) {final _that = this;
switch (_that) {
case _TrainingState():
return $default(_that.progress,_that.loading,_that.saving,_that.error);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( TrainingProgress progress,  bool loading,  bool saving,  TrainingError? error)?  $default,) {final _that = this;
switch (_that) {
case _TrainingState() when $default != null:
return $default(_that.progress,_that.loading,_that.saving,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class _TrainingState implements TrainingState {
  const _TrainingState({this.progress = TrainingProgress.empty, this.loading = true, this.saving = false, this.error});
  

@override@JsonKey() final  TrainingProgress progress;
@override@JsonKey() final  bool loading;
@override@JsonKey() final  bool saving;
@override final  TrainingError? error;

/// Create a copy of TrainingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TrainingStateCopyWith<_TrainingState> get copyWith => __$TrainingStateCopyWithImpl<_TrainingState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TrainingState&&(identical(other.progress, progress) || other.progress == progress)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.saving, saving) || other.saving == saving)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,progress,loading,saving,error);
}

@override
String toString() {
    return 'TrainingState(progress: $progress, loading: $loading, saving: $saving, error: $error)';
}


}

/// @nodoc
abstract mixin class _$TrainingStateCopyWith<$Res> implements $TrainingStateCopyWith<$Res> {
  factory _$TrainingStateCopyWith(_TrainingState value, $Res Function(_TrainingState) _then) = __$TrainingStateCopyWithImpl;
@override @useResult
$Res call({
 TrainingProgress progress, bool loading, bool saving, TrainingError? error
});




}
/// @nodoc
class __$TrainingStateCopyWithImpl<$Res>
    implements _$TrainingStateCopyWith<$Res> {
  __$TrainingStateCopyWithImpl(this._self, this._then);

  final _TrainingState _self;
  final $Res Function(_TrainingState) _then;

/// Create a copy of TrainingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? progress = null,Object? loading = null,Object? saving = null,Object? error = freezed,}) {
  return _then(_TrainingState(
progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as TrainingProgress,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as TrainingError?,
  ));
}


}

// dart format on
