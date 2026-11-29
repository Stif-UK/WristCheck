import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:wristcheck/util/images_util.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('wristcheck_img_limit_test_');
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  img.Image makeNoisyImage(int width, int height) {
    final random = Random(42);
    final image = img.Image(width: width, height: height);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        image.setPixelRgb(
          x,
          y,
          random.nextInt(256),
          random.nextInt(256),
          random.nextInt(256),
        );
      }
    }
    return image;
  }

  test('leaves files already within maxBytes untouched', () async {
    final file = File(p.join(tempDir.path, 'small.jpg'));
    final smallImage = img.Image(width: 200, height: 200);
    final originalBytes = img.encodeJpg(smallImage, quality: 70);
    await file.writeAsBytes(originalBytes, flush: true);

    await ImagesUtil.ensureImageWithinSizeLimit(
      file,
      maxBytes: ImagesUtil.maxImageSizeBytes,
    );

    expect(await file.readAsBytes(), equals(originalBytes));
  });

  test('caps dimensions and recompresses oversized image under maxBytes', () async {
    final file = File(p.join(tempDir.path, 'oversized_png.jpg'));
    final noisy = makeNoisyImage(1200, 1200);
    // Encode as PNG so initial size is several MB even at 1200x1200
    final pngBytes = img.encodePng(noisy);
    await file.writeAsBytes(pngBytes, flush: true);

    const int maxBytes = 150000;
    const int maxDimension = 800;
    expect(await file.length(), greaterThan(maxBytes));

    await ImagesUtil.ensureImageWithinSizeLimit(
      file,
      maxBytes: maxBytes,
      maxDimension: maxDimension,
    );

    final resultBytes = await file.readAsBytes();
    expect(resultBytes.length, lessThanOrEqualTo(maxBytes));

    final decoded = img.decodeJpg(resultBytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, lessThanOrEqualTo(maxDimension));
    expect(decoded.height, lessThanOrEqualTo(maxDimension));
  });

  test('progressively downscales when quality reduction alone is not enough', () async {
    final file = File(p.join(tempDir.path, 'very_tight_limit.jpg'));
    final noisy = makeNoisyImage(1000, 1000);
    final jpgBytes = img.encodeJpg(noisy, quality: 100);
    await file.writeAsBytes(jpgBytes, flush: true);

    const int tightMaxBytes = 25000;
    expect(await file.length(), greaterThan(tightMaxBytes));

    await ImagesUtil.ensureImageWithinSizeLimit(
      file,
      maxBytes: tightMaxBytes,
      maxDimension: 1000,
    );

    final resultBytes = await file.readAsBytes();
    expect(resultBytes.length, lessThanOrEqualTo(tightMaxBytes));

    final decoded = img.decodeJpg(resultBytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, lessThan(1000));
    expect(decoded.height, lessThan(1000));
  });

  test('handles missing file without throwing', () async {
    final missing = File(p.join(tempDir.path, 'does_not_exist.jpg'));
    final returned = await ImagesUtil.ensureImageWithinSizeLimit(missing);
    expect(returned.path, equals(missing.path));
    expect(await returned.exists(), isFalse);
  });
}
