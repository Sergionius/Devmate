// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ai_settings_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AiSettingsState {

 bool get loading; bool get saving; bool get testing; String get presetId; SearchProvider get searchProvider; AiSettingsOperationError? get error;
/// Create a copy of AiSettingsState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AiSettingsStateCopyWith<AiSettingsState> get copyWith => _$AiSettingsStateCopyWithImpl<AiSettingsState>(this as AiSettingsState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AiSettingsState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AiSettingsState&&(identical(other.loading, _this.loading) || other.loading == _this.loading)&&(identical(other.saving, _this.saving) || other.saving == _this.saving)&&(identical(other.testing, _this.testing) || other.testing == _this.testing)&&(identical(other.presetId, _this.presetId) || other.presetId == _this.presetId)&&(identical(other.searchProvider, _this.searchProvider) || other.searchProvider == _this.searchProvider)&&(identical(other.error, _this.error) || other.error == _this.error));
}


@override
int get hashCode {
  final _this = this as AiSettingsState;
  return Object.hash(runtimeType,_this.loading,_this.saving,_this.testing,_this.presetId,_this.searchProvider,_this.error);
}

@override
String toString() {
  final _this = this as AiSettingsState;
  return 'AiSettingsState(loading: ${_this.loading}, saving: ${_this.saving}, testing: ${_this.testing}, presetId: ${_this.presetId}, searchProvider: ${_this.searchProvider}, error: ${_this.error})';
}


}

/// @nodoc
abstract mixin class $AiSettingsStateCopyWith<$Res>  {
  factory $AiSettingsStateCopyWith(AiSettingsState value, $Res Function(AiSettingsState) _then) = _$AiSettingsStateCopyWithImpl;
@useResult
$Res call({
 bool loading, bool saving, bool testing, String presetId, SearchProvider searchProvider, AiSettingsOperationError? error
});




}
/// @nodoc
class _$AiSettingsStateCopyWithImpl<$Res>
    implements $AiSettingsStateCopyWith<$Res> {
  _$AiSettingsStateCopyWithImpl(this._self, this._then);

  final AiSettingsState _self;
  final $Res Function(AiSettingsState) _then;

/// Create a copy of AiSettingsState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? loading = null,Object? saving = null,Object? testing = null,Object? presetId = null,Object? searchProvider = null,Object? error = freezed,}) {
  return _then(AiSettingsState(
loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,testing: null == testing ? _self.testing : testing // ignore: cast_nullable_to_non_nullable
as bool,presetId: null == presetId ? _self.presetId : presetId // ignore: cast_nullable_to_non_nullable
as String,searchProvider: null == searchProvider ? _self.searchProvider : searchProvider // ignore: cast_nullable_to_non_nullable
as SearchProvider,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as AiSettingsOperationError?,
  ));
}

}


/// Adds pattern-matching-related methods to [AiSettingsState].
extension AiSettingsStatePatterns on AiSettingsState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AiSettingsState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AiSettingsState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AiSettingsState value)  $default,){
final _that = this;
switch (_that) {
case _AiSettingsState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AiSettingsState value)?  $default,){
final _that = this;
switch (_that) {
case _AiSettingsState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool loading,  bool saving,  bool testing,  String presetId,  SearchProvider searchProvider,  AiSettingsOperationError? error)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AiSettingsState() when $default != null:
return $default(_that.loading,_that.saving,_that.testing,_that.presetId,_that.searchProvider,_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool loading,  bool saving,  bool testing,  String presetId,  SearchProvider searchProvider,  AiSettingsOperationError? error)  $default,) {final _that = this;
switch (_that) {
case _AiSettingsState():
return $default(_that.loading,_that.saving,_that.testing,_that.presetId,_that.searchProvider,_that.error);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool loading,  bool saving,  bool testing,  String presetId,  SearchProvider searchProvider,  AiSettingsOperationError? error)?  $default,) {final _that = this;
switch (_that) {
case _AiSettingsState() when $default != null:
return $default(_that.loading,_that.saving,_that.testing,_that.presetId,_that.searchProvider,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class _AiSettingsState implements AiSettingsState {
  const _AiSettingsState({this.loading = true, this.saving = false, this.testing = false, this.presetId = 'custom', this.searchProvider = SearchProvider.exa, this.error});
  

@override@JsonKey() final  bool loading;
@override@JsonKey() final  bool saving;
@override@JsonKey() final  bool testing;
@override@JsonKey() final  String presetId;
@override@JsonKey() final  SearchProvider searchProvider;
@override final  AiSettingsOperationError? error;

/// Create a copy of AiSettingsState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AiSettingsStateCopyWith<_AiSettingsState> get copyWith => __$AiSettingsStateCopyWithImpl<_AiSettingsState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AiSettingsState&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.saving, saving) || other.saving == saving)&&(identical(other.testing, testing) || other.testing == testing)&&(identical(other.presetId, presetId) || other.presetId == presetId)&&(identical(other.searchProvider, searchProvider) || other.searchProvider == searchProvider)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,loading,saving,testing,presetId,searchProvider,error);
}

@override
String toString() {
    return 'AiSettingsState(loading: $loading, saving: $saving, testing: $testing, presetId: $presetId, searchProvider: $searchProvider, error: $error)';
}


}

/// @nodoc
abstract mixin class _$AiSettingsStateCopyWith<$Res> implements $AiSettingsStateCopyWith<$Res> {
  factory _$AiSettingsStateCopyWith(_AiSettingsState value, $Res Function(_AiSettingsState) _then) = __$AiSettingsStateCopyWithImpl;
@override @useResult
$Res call({
 bool loading, bool saving, bool testing, String presetId, SearchProvider searchProvider, AiSettingsOperationError? error
});




}
/// @nodoc
class __$AiSettingsStateCopyWithImpl<$Res>
    implements _$AiSettingsStateCopyWith<$Res> {
  __$AiSettingsStateCopyWithImpl(this._self, this._then);

  final _AiSettingsState _self;
  final $Res Function(_AiSettingsState) _then;

/// Create a copy of AiSettingsState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? loading = null,Object? saving = null,Object? testing = null,Object? presetId = null,Object? searchProvider = null,Object? error = freezed,}) {
  return _then(_AiSettingsState(
loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,testing: null == testing ? _self.testing : testing // ignore: cast_nullable_to_non_nullable
as bool,presetId: null == presetId ? _self.presetId : presetId // ignore: cast_nullable_to_non_nullable
as String,searchProvider: null == searchProvider ? _self.searchProvider : searchProvider // ignore: cast_nullable_to_non_nullable
as SearchProvider,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as AiSettingsOperationError?,
  ));
}


}

// dart format on
