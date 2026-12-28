import 'package:flutter/foundation.dart';

enum FailureCode {
  validation,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  expired,
  policyViolation,
  unconfiguredIntegration,
  storageError,
}

@immutable
class AppFailure {
  const AppFailure(this.code, this.message);

  final FailureCode code;
  final String message;

  @override
  String toString() => message;
}

@immutable
class ActionResult<T> {
  const ActionResult._({this.value, this.failure});

  factory ActionResult.ok(T value) => ActionResult._(value: value);
  factory ActionResult.err(FailureCode code, String message) =>
      ActionResult._(failure: AppFailure(code, message));

  final T? value;
  final AppFailure? failure;

  bool get isOk => failure == null;
  bool get isError => failure != null;
}
