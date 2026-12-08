import 'dart:convert';
import 'dart:io';

import 'package:beak_core/beak_core.dart';
import 'package:beak_storage_s3/beak_storage_s3.dart';

/// Stores a text file in an S3 bucket and prints a link to it that expires
/// after five minutes.
///
/// The bucket comes from the same variables a Beak server reads. Against the
/// MinIO of the Beak repository (`melos run up`), with its `.env.example`
/// loaded:
///
/// ```console
/// $ dart run example/beak_storage_s3_example.dart
/// http://localhost:29000/beak-uploads/examples/hello.txt?X-Amz-Algorithm=...
/// ```
Future<void> main() async {
  final Map<String, String> environment = Platform.environment;
  String required(String name) =>
      environment[name] ?? (throw StateError('Set $name.'));

  final BeakStorageRegistry registry = BeakStorageRegistry();
  registerS3Storage(registry);
  final BeakStorageDriver driver = registry.resolve(
    BeakS3Config(
      endpoint: Uri.parse(required('BEAK_S3_ENDPOINT')),
      bucket: required('BEAK_S3_BUCKET'),
      accessKey: required('BEAK_S3_ACCESS_KEY'),
      secretKey: required('BEAK_S3_SECRET_KEY'),
      region: required('BEAK_S3_REGION'),
      usePathStyle: environment['BEAK_S3_USE_PATH_STYLE'] == 'true',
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
  stdout.writeln(
    await driver.url(stored.key, expiresIn: const Duration(minutes: 5)),
  );
}
