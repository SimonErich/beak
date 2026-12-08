import 'dart:convert';
import 'dart:io';

import 'package:beak_core/beak_core.dart';
import 'package:beak_storage_ftp/beak_storage_ftp.dart';

/// Stores a text file on an FTP server and prints the public URL it is
/// served from.
///
/// The server comes from the same variables a Beak server reads:
///
/// ```console
/// $ BEAK_FTP_HOST=ftp.example.com BEAK_FTP_USER=uploads \
///   BEAK_FTP_PASSWORD=... BEAK_FTP_BASE_DIR=/var/www/uploads \
///   BEAK_FTP_PUBLIC_BASE_URL=https://cdn.example.com/uploads \
///   dart run example/beak_storage_ftp_example.dart
/// https://cdn.example.com/uploads/examples/hello.txt
/// ```
Future<void> main() async {
  final Map<String, String> environment = Platform.environment;
  String required(String name) =>
      environment[name] ?? (throw StateError('Set $name.'));

  final BeakStorageRegistry registry = BeakStorageRegistry();
  registerFtpStorage(registry);
  final BeakStorageDriver driver = registry.resolve(
    BeakFtpConfig(
      host: required('BEAK_FTP_HOST'),
      port: int.parse(environment['BEAK_FTP_PORT'] ?? '21'),
      user: required('BEAK_FTP_USER'),
      password: required('BEAK_FTP_PASSWORD'),
      baseDir: required('BEAK_FTP_BASE_DIR'),
      publicBaseUrl: Uri.parse(required('BEAK_FTP_PUBLIC_BASE_URL')),
    ),
  );

  final BeakStoredFile stored = await driver.put(
    BeakUpload(
      filename: 'hello.txt',
      mimeType: 'text/plain',
      bytes: utf8.encode('Hello from Beak.'),
    ),
    path: 'examples',
  );
  stdout.writeln(stored.url);
}
