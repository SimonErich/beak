part of '../beak_storage_config.dart';

/// Configures the FTP storage driver; consumed by `beak_storage_ftp`
/// package. `beak_core` owns the config surface so apps configure
/// storage without importing driver packages.
final class BeakFtpConfig extends BeakStorageConfig {
  /// Creates an FTP storage configuration.
  // --8<-- [start:BeakFtpConfig]
  const BeakFtpConfig({
    required this.host,
    this.port = 21,
    required this.user,
    required this.password,
    required this.baseDir,
    required this.publicBaseUrl,
    this.operationTimeout,
  });
  // --8<-- [end:BeakFtpConfig]

  /// FTP server host name.
  final String host;

  /// FTP server port.
  final int port;

  /// Login user name.
  final String user;

  /// Login password; redacted from [toString].
  final String password;

  /// Remote directory uploads are stored under.
  final String baseDir;

  /// Base URL stored files are publicly served from.
  final Uri publicBaseUrl;

  /// How long the driver waits for any one server reply or transfer step;
  /// `null` leaves the driver's own default (thirty seconds).
  final Duration? operationTimeout;

  @override
  String get driverId => 'ftp';

  @override
  String toString() =>
      'BeakFtpConfig(host: $host, port: $port, user: $user, '
      'baseDir: $baseDir, publicBaseUrl: $publicBaseUrl, '
      'operationTimeout: $operationTimeout, '
      'password: [redacted])';
}
