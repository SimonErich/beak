import 'dart:io';

import 'package:beak_backend/beak_backend.dart';
import 'package:test/test.dart';

void main() {
  test('beakBackendVersion is the version in pubspec.yaml', () {
    final RegExpMatch? declared = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(declared?.group(1), beakBackendVersion);
  });
}
