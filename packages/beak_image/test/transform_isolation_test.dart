import 'dart:typed_data';

import 'package:beak_core/beak_core.dart';
import 'package:beak_image/beak_image.dart';
import 'package:beak_image/src/transform_gate.dart';
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

/// A [width]x[height] PNG with a gradient, so resizing has real work to do.
Uint8List gradientPng(int width, int height) {
  final img.Image image = img.Image(width: width, height: height);
  for (final img.Pixel pixel in image) {
    pixel
      ..r = pixel.x % 256
      ..g = pixel.y % 256
      ..b = (pixel.x + pixel.y) % 256;
  }
  return img.encodePng(image);
}

const List<BeakImageTransform> pipeline = [
  BeakImageTransform.resize(widthInPixels: 120),
  BeakImageTransform.format(format: BeakImageFormat.jpg, quality: 70),
  BeakImageTransform.thumbnail(
    size: BeakDimensions(widthInPixels: 32, heightInPixels: 32),
  ),
];

void main() {
  final Uint8List source = gradientPng(480, 360);

  test('the event loop keeps turning while an image transforms', () async {
    var finished = false;
    final Future<BeakTransformedImage> pending = const ImageTransformRunner()
        .run(source, pipeline)
        .whenComplete(() => finished = true);
    // A timer only fires between events. Were the codec work done on this
    // isolate, the transform would have finished before the timer.
    await Future<void>.delayed(Duration.zero);
    expect(finished, isFalse);
    await pending;
    expect(finished, isTrue);
  });

  test('at most maxConcurrentTransforms run at once', () async {
    const ImageTransformRunner runner = ImageTransformRunner(
      maxConcurrentTransforms: 3,
    );
    final List<Future<BeakTransformedImage>> runs = [
      for (var i = 0; i < 6; i++) runner.run(source, pipeline),
    ];
    await Future<void>.delayed(Duration.zero);
    final TransformGate gate = transformGateOf(runner, 3);
    expect(gate.active, 3);
    expect(gate.waiting, 3);

    final List<BeakTransformedImage> results = await Future.wait(runs);
    expect(gate.active, 0);
    expect(gate.waiting, 0);
    for (final BeakTransformedImage result in results) {
      expect(result.bytes, results.first.bytes);
      expect(result.mimeType, 'image/jpeg');
      expect(
        result.dimensions,
        const BeakDimensions(widthInPixels: 120, heightInPixels: 90),
      );
      expect(
        result.variants['thumbnail']?.dimensions,
        const BeakDimensions(widthInPixels: 32, heightInPixels: 32),
      );
    }
  });

  test('errors raised in the isolate reach the caller typed', () async {
    final Uint8List truncated = Uint8List.sublistView(
      source,
      0,
      source.length ~/ 2,
    );
    await expectLater(
      const ImageTransformRunner().run(truncated, pipeline),
      throwsA(isA<BeakValidationException>()),
    );
    await expectLater(
      const ImageTransformRunner().run(source, const [
        BeakImageTransform.thumbnail(
          size: BeakDimensions(widthInPixels: 8, heightInPixels: 8),
        ),
        BeakImageTransform.thumbnail(
          size: BeakDimensions(widthInPixels: 16, heightInPixels: 16),
        ),
      ]),
      throwsA(isA<BeakConfigurationException>()),
    );
  });

  test('a limit below one is a configuration error', () async {
    await expectLater(
      const ImageTransformRunner(
        maxConcurrentTransforms: 0,
      ).run(source, const []),
      throwsA(
        isA<BeakConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('maxConcurrentTransforms'),
        ),
      ),
    );
  });

  test('the default limit is two', () {
    expect(const ImageTransformRunner().maxConcurrentTransforms, 2);
    expect(ImageTransformRunner.defaultMaxConcurrentTransforms, 2);
  });
}
