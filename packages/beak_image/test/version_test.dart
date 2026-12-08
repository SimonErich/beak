import 'dart:io';

import 'package:beak_image/beak_image.dart';
import 'package:test/test.dart';

void main() {
  test('beakImageVersion is the version in pubspec.yaml', () {
    final RegExpMatch? declared = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(declared?.group(1), beakImageVersion);
  });
}
