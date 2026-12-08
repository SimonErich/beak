import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:beak_core/beak_core.dart';
import 'package:crypto/crypto.dart';

/// The PBKDF2 iteration count [hashBeakPassword] uses unless told otherwise.
///
/// 100,000 rounds of HMAC-SHA256 cost about a quarter of a second in pure
/// Dart, which a login can pay without stalling the server (the derivation
/// runs in its own isolate). Raise it with the `iterations` argument when the
/// hardware allows: 600,000 (OWASP's figure for PBKDF2-SHA256) costs about 1.3
/// seconds. A stored hash keeps the count it was made with, and signing in
/// re-hashes any hash below the current default.
const int defaultBeakPasswordIterations = 100000;

const String _scheme = 'pbkdf2-sha256';
const int _saltLengthInBytes = 16;
const int _hashLengthInBytes = 32;
final RegExp _legacyHash = RegExp(r'^[0-9a-f]{64}$');

/// What checking a presented password against a stored hash found.
enum BeakPasswordVerdict {
  /// The password does not match, or the stored hash is unusable.
  invalid,

  /// The password matches and the stored hash is current.
  valid,

  /// The password matches, but the stored hash is a legacy unsalted one or was
  /// made with fewer iterations than the default: store a fresh hash.
  validNeedsRehash,
}

/// Hashes [password] with salted PBKDF2-HMAC-SHA256 — what
/// [BeakUserAccount]s store instead of plaintext.
///
/// The result reads `pbkdf2-sha256$<iterations>$<salt>$<hash>`: a random salt
/// per call and the iteration count travel with the hash, so two calls give
/// two hashes and the count can be raised later. [secret] is mixed into the
/// salt as a server-side pepper; the same [secret] must be supplied to
/// [BeakAuthSessions] so login can recompute and compare the hash. Keep it out
/// of source (load it from the environment). This call blocks for the whole
/// derivation (about a quarter of a second at the default), which suits
/// start-up and seeding code; login derives off the request isolate.
///
/// ```dart
/// final account = BeakUserAccount(
///   username: 'admin',
///   passwordHash: hashBeakPassword('s3cret', secret: authSecret),
///   principal: const BeakPrincipal(id: 'admin', roles: {'admin'}),
/// );
/// ```
// --8<-- [start:hashBeakPassword]
String hashBeakPassword(
  String password, {
  required String secret,
  int iterations = defaultBeakPasswordIterations,
}) {
  if (iterations < 1) {
    throw BeakConfigurationException(
      'Password hashing needs at least one iteration, got $iterations.',
    );
  }
  final random = Random.secure();
  final salt = Uint8List.fromList([
    for (var i = 0; i < _saltLengthInBytes; i += 1) random.nextInt(256),
  ]);
  return _encode(
    iterations,
    salt,
    _derive(password, salt, secret: secret, iterations: iterations),
  );
}
// --8<-- [end:hashBeakPassword]

/// Checks [password] against [storedHash] without revealing where they differ,
/// and says whether the stored hash should be replaced.
///
/// Understands the format [hashBeakPassword] writes and the legacy unsalted
/// HMAC-SHA256 hex digest older versions stored (which verify as
/// [BeakPasswordVerdict.validNeedsRehash]). A null or malformed [storedHash]
/// still pays for one derivation, so the time a check takes does not tell a
/// caller whether an account exists. The derivation runs in its own isolate.
Future<BeakPasswordVerdict> verifyBeakPassword(
  String password,
  String? storedHash, {
  required String secret,
}) async {
  final _StoredHash? parsed = storedHash == null
      ? null
      : _StoredHash.parse(storedHash);
  if (parsed == null) {
    if (storedHash != null &&
        _legacyHash.hasMatch(storedHash) &&
        _sameText(storedHash, _legacyDigest(password, secret))) {
      return BeakPasswordVerdict.validNeedsRehash;
    }
    await Isolate.run(
      () => _derive(
        password,
        Uint8List(_saltLengthInBytes),
        secret: secret,
        iterations: defaultBeakPasswordIterations,
      ),
    );
    return BeakPasswordVerdict.invalid;
  }
  final int iterations = parsed.iterations;
  final Uint8List salt = parsed.salt;
  final Uint8List derived = await Isolate.run(
    () => _derive(password, salt, secret: secret, iterations: iterations),
  );
  if (!_sameBytes(derived, parsed.hash)) {
    return BeakPasswordVerdict.invalid;
  }
  return iterations < defaultBeakPasswordIterations
      ? BeakPasswordVerdict.validNeedsRehash
      : BeakPasswordVerdict.valid;
}

/// Hashes [password] like [hashBeakPassword], derived in its own isolate.
Future<String> hashBeakPasswordInBackground(
  String password, {
  required String secret,
}) => Isolate.run(() => hashBeakPassword(password, secret: secret));

/// PBKDF2-HMAC-SHA256 (RFC 8018) of [password] over [salt], [iterations]
/// rounds, [lengthInBytes] bytes long.
Uint8List pbkdf2HmacSha256(
  List<int> password,
  List<int> salt, {
  required int iterations,
  int lengthInBytes = _hashLengthInBytes,
}) {
  final hmac = Hmac(sha256, password);
  final blocks = (lengthInBytes + 31) ~/ 32;
  final output = BytesBuilder(copy: false);
  for (var block = 1; block <= blocks; block += 1) {
    final counter = Uint8List(4)..buffer.asByteData().setUint32(0, block);
    var u = Uint8List.fromList(hmac.convert([...salt, ...counter]).bytes);
    final t = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i += 1) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (var j = 0; j < t.length; j += 1) {
        t[j] ^= u[j];
      }
    }
    output.add(t);
  }
  return Uint8List.sublistView(output.takeBytes(), 0, lengthInBytes);
}

Uint8List _derive(
  String password,
  Uint8List salt, {
  required String secret,
  required int iterations,
}) => pbkdf2HmacSha256(utf8.encode(password), [
  ...salt,
  ...utf8.encode(secret),
], iterations: iterations);

String _legacyDigest(String password, String secret) =>
    Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(password)).toString();

String _encode(int iterations, Uint8List salt, Uint8List hash) =>
    '$_scheme\$$iterations\$${base64.encode(salt)}\$${base64.encode(hash)}';

final class _StoredHash {
  const _StoredHash(this.iterations, this.salt, this.hash);

  final int iterations;
  final Uint8List salt;
  final Uint8List hash;

  static _StoredHash? parse(String text) {
    final List<String> parts = text.split(r'$');
    if (parts.length != 4 || parts[0] != _scheme) {
      return null;
    }
    final int? iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1) {
      return null;
    }
    try {
      return _StoredHash(
        iterations,
        base64.decode(parts[2]),
        base64.decode(parts[3]),
      );
    } on FormatException {
      return null;
    }
  }
}

bool _sameBytes(List<int> a, List<int> b) {
  int difference = a.length ^ b.length;
  final int length = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < length; i += 1) {
    difference |= (i < a.length ? a[i] : 0) ^ (i < b.length ? b[i] : 0);
  }
  return difference == 0;
}

bool _sameText(String a, String b) => _sameBytes(a.codeUnits, b.codeUnits);
