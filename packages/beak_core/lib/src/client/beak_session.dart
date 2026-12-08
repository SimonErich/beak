import '../auth/beak_principal.dart';
import '../common/beak_exception.dart';
import '../common/json_support.dart';

/// A signed-in session: the bearer token every later request carries, and the
/// [BeakPrincipal] the backend says it belongs to.
///
/// Returned by `BeakClient.login`. The token is opaque — it names a session
/// the server holds, not a claim the client can rewrite.
final class BeakSession {
  /// Creates a session for [principal] identified by [token].
  const BeakSession({required this.token, required this.principal});

  /// Decodes the `/api/auth/login` response.
  ///
  /// Throws a [BeakConfigurationException] on malformed input.
  factory BeakSession.fromJson(Map<String, Object?> json) => BeakSession(
    token: requireJsonString(json, 'token', 'BeakSession'),
    principal: BeakPrincipal.fromJson(
      requireJsonMap(json, 'principal', 'BeakSession'),
    ),
  );

  /// The bearer token authenticating later requests.
  final String token;

  /// The signed-in account and the roles the backend granted it, for a panel
  /// that hides what a role cannot use. The API enforces them regardless.
  final BeakPrincipal principal;

  @override
  String toString() => 'BeakSession($principal)';
}
