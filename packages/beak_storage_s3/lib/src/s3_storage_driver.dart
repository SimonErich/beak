import 'dart:typed_data';

import 'package:beak_core/beak_core.dart';

import 'http_s3_object_client.dart';
import 's3_object_client.dart';
import 'sigv4_signer.dart';

/// Stores files in an S3-compatible bucket (AWS S3, MinIO, ...) configured
/// by a [BeakS3Config] — Beak's production storage driver.
///
/// Public URLs prefer the configured [BeakS3Config.publicBaseUrl] (e.g. a
/// CDN); without one they address the bucket directly, path-style
/// (`endpoint/bucket/key`, as MinIO requires) or virtual-host style
/// (`bucket.endpoint/key`) per [BeakS3Config.usePathStyle]. Every method
/// validates the key and wraps any client/transport failure in a
/// [BeakStorageException] so no raw S3 error escapes.
///
/// The content type an upload declares is the client's word, and the bucket
/// (or a CDN in front of it) serves the object with it. So a type a browser
/// would run as a page or script (HTML, SVG, XML, JavaScript) is stored as
/// `application/octet-stream` with `Content-Disposition: attachment`: it
/// downloads instead of executing in the bucket's origin. The returned
/// [BeakStoredFile] keeps the declared type.
///
/// Prefer [registerS3Storage] + a `BeakStorageRegistry` to build one from
/// config; construct directly only when injecting a test [S3ObjectClient]:
///
/// ```dart
/// final driver = S3StorageDriver(BeakS3Config(
///   endpoint: Uri.parse('http://localhost:29000'),
///   bucket: 'uploads',
///   accessKey: 'minioadmin',
///   secretKey: 'minioadmin',
///   region: 'us-east-1',
///   usePathStyle: true,
/// ));
///
/// final stored = await driver.put(upload, path: 'products/42');
/// final signed = await driver.url(stored.key, expiresIn: Duration(hours: 1));
/// ```
final class S3StorageDriver implements BeakStorageDriver {
  /// Creates a driver for [config]; [client] overrides the wire client for
  /// tests (default: a [HttpS3ObjectClient] built from [config]).
  // --8<-- [start:constructors]
  S3StorageDriver(BeakS3Config config, {S3ObjectClient? client})
    : _config = config,
      _client = client ?? HttpS3ObjectClient(config);

  /// Creates the driver from its [BeakS3Config], talking through a
  /// [HttpS3ObjectClient] whose requests time out after [operationTimeout],
  /// else after [BeakS3Config.operationTimeout], else after
  /// [HttpS3ObjectClient.defaultOperationTimeout].
  ///
  /// Throws a [BeakConfigurationException] for any other config type; the
  /// signature matches [BeakStorageRegistry.register] on purpose, which is how
  /// [registerS3Storage] wires this factory in.
  factory S3StorageDriver.fromConfig(
    BeakStorageConfig config, {
    Duration? operationTimeout,
  }) => switch (config) {
    BeakS3Config() => S3StorageDriver(
      config,
      client: HttpS3ObjectClient(
        config,
        operationTimeout:
            operationTimeout ??
            config.operationTimeout ??
            HttpS3ObjectClient.defaultOperationTimeout,
      ),
    ),
    _ => throw BeakConfigurationException(
      'S3StorageDriver requires a BeakS3Config, '
      'got ${config.runtimeType}.',
    ),
  };
  // --8<-- [end:constructors]

  final BeakS3Config _config;
  final S3ObjectClient _client;

  @override
  String get id => 's3';

  /// Stores [upload] under `path/filename`.
  ///
  /// An active content type (see the class doc) is stored as
  /// `application/octet-stream` with `Content-Disposition: attachment`; every
  /// other type is stored as declared.
  @override
  Future<BeakStoredFile> put(BeakUpload upload, {required String path}) async {
    final String key = BeakStorageKeys.join(
      path: path,
      filename: upload.filename,
    );
    final bool active = BeakActiveContent.isActive(upload.mimeType);
    await _guard('put', key, () {
      return _client.putObject(
        bucket: _config.bucket,
        key: key,
        bytes: upload.bytes,
        contentType: active ? 'application/octet-stream' : upload.mimeType,
        contentDisposition: active ? 'attachment' : null,
      );
    });
    return BeakStoredFile(
      key: key,
      url: _publicUrlFor(key),
      sizeInBytes: upload.sizeInBytes,
      mimeType: upload.mimeType,
    );
  }

  /// Downloads the bytes stored under [key].
  ///
  /// Throws a [BeakStorageException] when [key] is invalid or no object is
  /// stored under it.
  @override
  Future<Uint8List> get(String key) async {
    BeakStorageKeys.validate(key);
    final Uint8List? bytes = await _guard('get', key, () {
      return _client.getObject(bucket: _config.bucket, key: key);
    });
    if (bytes == null) {
      throw BeakStorageException('No file is stored under "$key".');
    }
    return bytes;
  }

  /// Deletes the object stored under [key].
  ///
  /// Throws a [BeakStorageException] when [key] is invalid or no object is
  /// stored under it, so deleting an absent file is an error (unlike the
  /// idempotent underlying S3 delete).
  @override
  Future<void> delete(String key) async {
    BeakStorageKeys.validate(key);
    await _guard('delete', key, () async {
      final bool present = await _client.objectExists(
        bucket: _config.bucket,
        key: key,
      );
      if (!present) {
        throw BeakStorageException('No file is stored under "$key".');
      }
      await _client.removeObject(bucket: _config.bucket, key: key);
    });
  }

  /// A presigned GET URL when [expiresIn] is given, else the public URL.
  ///
  /// S3 accepts a lifetime from one second to seven days, so [expiresIn] is
  /// held to that range rather than failing every request.
  ///
  /// A configured [BeakS3Config.publicBaseUrl] always wins: it names the
  /// address browsers read from (a CDN or proxy), while a presigned link
  /// would point at the bucket endpoint, which is often reachable from the
  /// server only.
  @override
  Future<Uri> url(String key, {Duration? expiresIn}) async {
    BeakStorageKeys.validate(key);
    if (expiresIn == null || _config.publicBaseUrl != null) {
      return _publicUrlFor(key);
    }
    return _guard('presign', key, () {
      return _client.presignedGetUrl(
        bucket: _config.bucket,
        key: key,
        expiresIn: _withinS3Limits(expiresIn),
      );
    });
  }

  @override
  Future<bool> exists(String key) async {
    BeakStorageKeys.validate(key);
    return _guard('exists', key, () {
      return _client.objectExists(bucket: _config.bucket, key: key);
    });
  }

  /// Runs [operation], rethrowing Beak's own exceptions untouched and
  /// wrapping every client/transport error in a [BeakStorageException] so no
  /// raw client exception crosses the driver boundary.
  // --8<-- [start:guard]
  Future<T> _guard<T>(
    String operationName,
    String key,
    Future<T> Function() operation,
  ) async {
    try {
      return await operation();
    } on BeakException {
      rethrow;
    } on Object catch (error) {
      throw BeakStorageException('S3 $operationName failed for "$key": $error');
    }
  }
  // --8<-- [end:guard]

  static Duration _withinS3Limits(Duration expiresIn) {
    const Duration shortest = Duration(seconds: 1);
    const Duration longest = Duration(
      seconds: SigV4Signer.maxPresignLifetimeInSeconds,
    );
    if (expiresIn < shortest) {
      return shortest;
    }
    return expiresIn > longest ? longest : expiresIn;
  }

  Uri _publicUrlFor(String key) {
    final Uri? publicBaseUrl = _config.publicBaseUrl;
    if (publicBaseUrl != null) {
      return BeakStorageKeys.appendToBaseUrl(publicBaseUrl, key);
    }
    if (_config.usePathStyle) {
      return BeakStorageKeys.appendToBaseUrl(
        _config.endpoint,
        '${_config.bucket}/$key',
      );
    }
    final Uri endpoint = _config.endpoint;
    return BeakStorageKeys.appendToBaseUrl(
      endpoint.replace(host: '${_config.bucket}.${endpoint.host}'),
      key,
    );
  }
}

/// Registers the S3 driver factory under `'s3'` so [BeakStorageRegistry]
/// resolves [BeakS3Config]s to an [S3StorageDriver] whose requests time out
/// after [operationTimeout], else after [BeakS3Config.operationTimeout], else
/// after the client's default.
///
/// Call once during startup, before resolving any storage config:
///
/// ```dart
/// final registry = BeakStorageRegistry();
/// registerS3Storage(registry);
/// final driver = registry.resolve(s3Config); // -> S3StorageDriver
/// ```
void registerS3Storage(
  BeakStorageRegistry registry, {
  Duration? operationTimeout,
}) {
  registry.register(
    's3',
    (config) =>
        S3StorageDriver.fromConfig(config, operationTimeout: operationTimeout),
  );
}
