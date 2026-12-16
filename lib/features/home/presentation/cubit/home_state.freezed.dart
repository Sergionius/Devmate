// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'home_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$HomeState {

 List<InterviewTopic> get topics; TrainingProgress get progress; bool get progressLoading; bool get progressLoadFailed; bool get creatingTopic; bool get topicCreationFailed;
/// Create a copy of HomeState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HomeStateCopyWith<HomeState> get copyWith => _$HomeStateCopyWithImpl<HomeState>(this as HomeState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HomeState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HomeState&&const DeepCollectionEquality().equals(other.topics, _this.topics)&&(identical(other.progress, _this.progress) || other.progress == _this.progress)&&(identical(other.progressLoading, _this.progressLoading) || other.progressLoading == _this.progressLoading)&&(identical(other.progressLoadFailed, _this.progressLoadFailed) || other.progressLoadFailed == _this.progressLoadFailed)&&(identical(other.creatingTopic, _this.creatingTopic) || other.creatingTopic == _this.creatingTopic)&&(identical(other.topicCreationFailed, _this.topicCreationFailed) || other.topicCreationFailed == _this.topicCreationFailed));
}


@override
int get hashCode {
  final _this = this as HomeState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.topics),_this.progress,_this.progressLoading,_this.progressLoadFailed,_this.creatingTopic,_this.topicCreationFailed);
}

@override
String toString() {
  final _this = this as HomeState;
  return 'HomeState(topics: ${_this.topics}, progress: ${_this.progress}, progressLoading: ${_this.progressLoading}, progressLoadFailed: ${_this.progressLoadFailed}, creatingTopic: ${_this.creatingTopic}, topicCreationFailed: ${_this.topicCreationFailed})';
}


}

/// @nodoc
abstract mixin class $HomeStateCopyWith<$Res>  {
  factory $HomeStateCopyWith(HomeState value, $Res Function(HomeState) _then) = _$HomeStateCopyWithImpl;
@useResult
$Res call({
 List<InterviewTopic> topics, TrainingProgress progress, bool progressLoading, bool progressLoadFailed, bool creatingTopic, bool topicCreationFailed
});




}
/// @nodoc
class _$HomeStateCopyWithImpl<$Res>
    implements $HomeStateCopyWith<$Res> {
  _$HomeStateCopyWithImpl(this._self, this._then);

  final HomeState _self;
  final $Res Function(HomeState) _then;

/// Create a copy of HomeState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? topics = null,Object? progress = null,Object? progressLoading = null,Object? progressLoadFailed = null,Object? creatingTopic = null,Object? topicCreationFailed = null,}) {
  return _then(HomeState(
topics: null == topics ? _self.topics : topics // ignore: cast_nullable_to_non_nullable
as List<InterviewTopic>,progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as TrainingProgress,progressLoading: null == progressLoading ? _self.progressLoading : progressLoading // ignore: cast_nullable_to_non_nullable
as bool,progressLoadFailed: null == progressLoadFailed ? _self.progressLoadFailed : progressLoadFailed // ignore: cast_nullable_to_non_nullable
as bool,creatingTopic: null == creatingTopic ? _self.creatingTopic : creatingTopic // ignore: cast_nullable_to_non_nullable
as bool,topicCreationFailed: null == topicCreationFailed ? _self.topicCreationFailed : topicCreationFailed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [HomeState].
extension HomeStatePatterns on HomeState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HomeState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HomeState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HomeState value)  $default,){
final _that = this;
switch (_that) {
case _HomeState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HomeState value)?  $default,){
final _that = this;
switch (_that) {
case _HomeState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<InterviewTopic> topics,  TrainingProgress progress,  bool progressLoading,  bool progressLoadFailed,  bool creatingTopic,  bool topicCreationFailed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HomeState() when $default != null:
return $default(_that.topics,_that.progress,_that.progressLoading,_that.progressLoadFailed,_that.creatingTopic,_that.topicCreationFailed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<InterviewTopic> topics,  TrainingProgress progress,  bool progressLoading,  bool progressLoadFailed,  bool creatingTopic,  bool topicCreationFailed)  $default,) {final _that = this;
switch (_that) {
case _HomeState():
return $default(_that.topics,_that.progress,_that.progressLoading,_that.progressLoadFailed,_that.creatingTopic,_that.topicCreationFailed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<InterviewTopic> topics,  TrainingProgress progress,  bool progressLoading,  bool progressLoadFailed,  bool creatingTopic,  bool topicCreationFailed)?  $default,) {final _that = this;
switch (_that) {
case _HomeState() when $default != null:
return $default(_that.topics,_that.progress,_that.progressLoading,_that.progressLoadFailed,_that.creatingTopic,_that.topicCreationFailed);case _:
  return null;

}
}

}

/// @nodoc


class _HomeState implements HomeState {
  const _HomeState({ List<InterviewTopic> topics = const <InterviewTopic>[], this.progress = TrainingProgress.empty, this.progressLoading = true, this.progressLoadFailed = false, this.creatingTopic = false, this.topicCreationFailed = false}): _topics = topics;
  

 final  List<InterviewTopic> _topics;
@override@JsonKey() List<InterviewTopic> get topics {
  if (_topics is EqualUnmodifiableListView) return _topics;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_topics);
}

@override@JsonKey() final  TrainingProgress progress;
@override@JsonKey() final  bool progressLoading;
@override@JsonKey() final  bool progressLoadFailed;
@override@JsonKey() final  bool creatingTopic;
@override@JsonKey() final  bool topicCreationFailed;

/// Create a copy of HomeState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HomeStateCopyWith<_HomeState> get copyWith => __$HomeStateCopyWithImpl<_HomeState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HomeState&&const DeepCollectionEquality().equals(other.topics, _topics)&&(identical(other.progress, progress) || other.progress == progress)&&(identical(other.progressLoading, progressLoading) || other.progressLoading == progressLoading)&&(identical(other.progressLoadFailed, progressLoadFailed) || other.progressLoadFailed == progressLoadFailed)&&(identical(other.creatingTopic, creatingTopic) || other.creatingTopic == creatingTopic)&&(identical(other.topicCreationFailed, topicCreationFailed) || other.topicCreationFailed == topicCreationFailed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_topics),progress,progressLoading,progressLoadFailed,creatingTopic,topicCreationFailed);
}

@override
String toString() {
    return 'HomeState(topics: $topics, progress: $progress, progressLoading: $progressLoading, progressLoadFailed: $progressLoadFailed, creatingTopic: $creatingTopic, topicCreationFailed: $topicCreationFailed)';
}


}

/// @nodoc
abstract mixin class _$HomeStateCopyWith<$Res> implements $HomeStateCopyWith<$Res> {
  factory _$HomeStateCopyWith(_HomeState value, $Res Function(_HomeState) _then) = __$HomeStateCopyWithImpl;
@override @useResult
$Res call({
 List<InterviewTopic> topics, TrainingProgress progress, bool progressLoading, bool progressLoadFailed, bool creatingTopic, bool topicCreationFailed
});




}
/// @nodoc
class __$HomeStateCopyWithImpl<$Res>
    implements _$HomeStateCopyWith<$Res> {
  __$HomeStateCopyWithImpl(this._self, this._then);

  final _HomeState _self;
  final $Res Function(_HomeState) _then;

/// Create a copy of HomeState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? topics = null,Object? progress = null,Object? progressLoading = null,Object? progressLoadFailed = null,Object? creatingTopic = null,Object? topicCreationFailed = null,}) {
  return _then(_HomeState(
topics: null == topics ? _self._topics : topics // ignore: cast_nullable_to_non_nullable
as List<InterviewTopic>,progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as TrainingProgress,progressLoading: null == progressLoading ? _self.progressLoading : progressLoading // ignore: cast_nullable_to_non_nullable
as bool,progressLoadFailed: null == progressLoadFailed ? _self.progressLoadFailed : progressLoadFailed // ignore: cast_nullable_to_non_nullable
as bool,creatingTopic: null == creatingTopic ? _self.creatingTopic : creatingTopic // ignore: cast_nullable_to_non_nullable
as bool,topicCreationFailed: null == topicCreationFailed ? _self.topicCreationFailed : topicCreationFailed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
