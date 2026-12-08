import 'package:beak_core/beak_core.dart';

/// Receives the failures an operator has to hear about: errors the server
/// could not type, and typed ones whose detail describes the server rather
/// than the request. The caller only ever gets an opaque answer for these, so
/// this listener is the only place they surface.
typedef BeakUnexpectedErrorListener =
    void Function(Object error, StackTrace stackTrace);

/// Whether [error] is one a [BeakUnexpectedErrorListener] must receive.
///
/// Anything that is not a [BeakException] is, and so are the typed failures
/// whose message describes the server instead of the request: a
/// [BeakStorageException] (the system behind a storage driver), a
/// [BeakConfigurationException] (how the server is wired) and a
/// [BeakInternalException] (a broken invariant). Every other
/// [BeakException] is an answer to the caller, not news for the operator.
bool beakIsUnexpectedError(Object error) => switch (error) {
  BeakStorageException() ||
  BeakConfigurationException() ||
  BeakInternalException() => true,
  BeakException() => false,
  _ => true,
};
