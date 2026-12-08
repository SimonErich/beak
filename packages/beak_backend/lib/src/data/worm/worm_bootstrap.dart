import 'package:beak_core/beak_core.dart';
import 'package:meta/meta.dart';
import 'package:worm/worm.dart';
import 'package:worm_postgres/worm_postgres.dart';
import 'package:worm_sqlite/worm_sqlite.dart';

import '../../config/beak_backend_config.dart';

/// Maps a `DATABASE_URL` onto worm's Postgres connection config.
///
/// Accepts `postgres://` / `postgresql://` URLs with a host and database
/// name; the port defaults to 5432 and `sslmode` selects TLS as
/// [_tlsOf] describes. Throws a [BeakConfigurationException] for anything
/// else.
///
/// Internal to `beak_backend`, and kept out of its public library: a project
/// names its database with [adapterFromUrl] or [initializeBeakDatabase].
@internal
ConnectionConfig postgresConnectionConfig(
  Uri databaseUrl, {
  int poolSize = 10,
}) {
  if (databaseUrl.scheme != 'postgres' && databaseUrl.scheme != 'postgresql') {
    throw BeakConfigurationException(
      'DATABASE_URL must use the postgres:// scheme, got '
      '"${databaseUrl.scheme}".',
    );
  }
  final String database = databaseUrl.pathSegments.isEmpty
      ? ''
      : databaseUrl.pathSegments.first;
  if (database.isEmpty) {
    throw const BeakConfigurationException(
      'DATABASE_URL is missing the database name '
      '(postgres://user:pass@host:5432/db).',
    );
  }
  String? username;
  String? password;
  final String userInfo = databaseUrl.userInfo;
  if (userInfo.isNotEmpty) {
    final int separatorIndex = userInfo.indexOf(':');
    username = Uri.decodeComponent(
      separatorIndex < 0 ? userInfo : userInfo.substring(0, separatorIndex),
    );
    password = separatorIndex < 0
        ? null
        : Uri.decodeComponent(userInfo.substring(separatorIndex + 1));
  }
  final _Tls tls = _tlsOf(databaseUrl);
  return ConnectionConfig(
    driver: 'postgres',
    host: databaseUrl.host,
    port: databaseUrl.hasPort ? databaseUrl.port : 5432,
    database: database,
    username: username,
    password: password,
    useSsl: tls != _Tls.off,
    verifyCertificate: tls == _Tls.verified,
    poolSize: poolSize,
  );
}

/// How a connection uses TLS.
enum _Tls {
  /// Plain TCP.
  off,

  /// Encrypted, accepting any certificate.
  encrypted,

  /// Encrypted, with the certificate chain and host name verified.
  verified,
}

/// The TLS a `DATABASE_URL`'s `sslmode` asks for, read the way libpq reads it
/// as far as the driver can follow.
///
/// `disable`, `allow` and no `sslmode` connect without TLS. `prefer` and
/// `require` encrypt; the driver cannot fall back to plain TCP, so `prefer`
/// fails against a server without TLS instead of silently dropping it.
/// `verify-ca` and `verify-full` also verify the certificate (the driver
/// checks the host name too, so `verify-ca` is the stricter `verify-full`).
/// Any other value is refused: a typo must not turn TLS off.
_Tls _tlsOf(Uri databaseUrl) =>
    switch (databaseUrl.queryParameters['sslmode']) {
      null || 'disable' || 'allow' => _Tls.off,
      'prefer' || 'require' => _Tls.encrypted,
      'verify-ca' || 'verify-full' => _Tls.verified,
      final String other => throw BeakConfigurationException(
        'DATABASE_URL has sslmode=$other; use disable, require, verify-ca or '
        'verify-full.',
      ),
    };

/// Builds the adapter [databaseUrl] names: SQLite for a `sqlite:` URL,
/// Postgres otherwise.
///
/// The one place that maps a URL scheme to a driver, so `beak dev`, the
/// migration CLI and a hand-built server cannot disagree about what
/// `DATABASE_URL` means. A Postgres adapter connects lazily, opening a pool
/// of at most [poolSize] connections on first use.
// --8<-- [start:adapterFromUrl]
DatabaseAdapter adapterFromUrl(Uri databaseUrl, {int poolSize = 10}) {
  if (isSqliteUrl(databaseUrl)) {
    final String? path = sqliteFilePathOf(databaseUrl);
    return path == null ? SqliteAdapter.memory() : SqliteAdapter.open(path);
  }
  return _postgresAdapterFromUrl(databaseUrl, poolSize: poolSize);
}
// --8<-- [end:adapterFromUrl]

PostgresAdapter _postgresAdapterFromUrl(Uri databaseUrl, {int poolSize = 10}) =>
    PostgresAdapter(
      pool: PostgresConnectionPool.fromConfig(
        postgresConnectionConfig(databaseUrl, poolSize: poolSize),
      ),
    );

/// Initializes worm once at startup on the database [config] points at;
/// pair with `Worm.reset()` on shutdown.
///
/// Registers a single `'default'` adapter chosen by the URL scheme — SQLite
/// for `sqlite:`, Postgres otherwise, with a pool of
/// [BeakBackendConfig.databasePoolSize] connections. Call once before serving requests;
/// calling it twice without a [Worm.reset] in between throws.
/// `BeakServeHost.serve` calls it for you.
///
/// ```dart
/// await initializeBeakDatabase(config);
/// try {
///   await serve(handler, config.host, config.port);
/// } finally {
///   await Worm.reset();
/// }
/// ```
// --8<-- [start:initializeBeakDatabase]
Future<void> initializeBeakDatabase(BeakBackendConfig config) =>
    Worm.initialize(
      config: const WormConfig(),
      adapters: <String, DatabaseAdapter>{
        'default': adapterFromUrl(
          config.databaseUrl,
          poolSize: config.databasePoolSize,
        ),
      },
    );

// --8<-- [end:initializeBeakDatabase]
