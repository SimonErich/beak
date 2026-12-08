import 'dart:io';

import 'package:beak_storage_ftp/beak_storage_ftp.dart';
import 'package:test/test.dart';

void main() {
  test('beakStorageFtpVersion is the version in pubspec.yaml', () {
    final RegExpMatch? declared = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(declared?.group(1), beakStorageFtpVersion);
  });
}
