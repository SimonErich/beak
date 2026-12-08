import 'dart:io';

import 'package:beak_storage_s3/beak_storage_s3.dart';
import 'package:test/test.dart';

void main() {
  test('beakStorageS3Version is the version in pubspec.yaml', () {
    final RegExpMatch? declared = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(declared?.group(1), beakStorageS3Version);
  });
}
