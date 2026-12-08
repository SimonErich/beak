import 'dart:io';

import 'package:beak_core/beak_core.dart';
import 'package:beak_image/beak_image.dart';

/// Resizes the image named on the command line to 1200 pixels wide, encodes
/// it as WebP with a 200 x 200 thumbnail, and writes both next to it. For a
/// 1600 x 900 photo:
///
/// ```console
/// $ dart run example/beak_image_example.dart photo.png
/// photo.png.webp: image/webp, 1200 x 675
/// photo.png.thumbnail.webp: image/webp, 200 x 200
/// ```
Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) {
    stderr.writeln('Usage: dart run example/beak_image_example.dart <image>');
    exitCode = 64;
    return;
  }
  final String path = arguments.single;
  const ImageTransformRunner runner = ImageTransformRunner();
  final BeakTransformedImage result = await runner
      .run(await File(path).readAsBytes(), const [
        BeakImageTransform.resize(widthInPixels: 1200),
        BeakImageTransform.webp(),
        BeakImageTransform.thumbnail(
          size: BeakDimensions(widthInPixels: 200, heightInPixels: 200),
        ),
      ]);
  await _write('$path.webp', result);
  final BeakTransformedImage? thumbnail = result.variants['thumbnail'];
  if (thumbnail != null) {
    await _write('$path.thumbnail.webp', thumbnail);
  }
}

Future<void> _write(String path, BeakTransformedImage image) async {
  await File(path).writeAsBytes(image.bytes);
  final BeakDimensions size = image.dimensions;
  stdout.writeln(
    '$path: ${image.mimeType}, '
    '${size.widthInPixels} x ${size.heightInPixels}',
  );
}
