import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class TargetImageSize {
  final int width;
  final int height;

  const TargetImageSize(this.width, this.height);
}

/// 长边最多 1600 像素，防止超高像素相册图片解码时占满内存。
TargetImageSize targetBackgroundSize(
  int width,
  int height, {
  int maxDimension = 1600,
}) {
  if (width <= 0 || height <= 0) {
    throw const FormatException('图片尺寸无效');
  }
  final longest = width > height ? width : height;
  if (longest <= maxDimension) return TargetImageSize(width, height);
  final scale = maxDimension / longest;
  return TargetImageSize(
    (width * scale).round().clamp(1, maxDimension),
    (height * scale).round().clamp(1, maxDimension),
  );
}

Future<String> prepareCustomBackground(String sourcePath) async {
  final source = File(sourcePath);
  final length = await source.length();
  if (length <= 0) throw const FormatException('图片为空');
  if (length > 32 * 1024 * 1024) {
    throw const FormatException('图片超过 32 MB，请先选择较小的图片');
  }
  final bytes = await source.readAsBytes();
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final size = targetBackgroundSize(descriptor.width, descriptor.height);
    codec = await descriptor.instantiateCodec(
      targetWidth: size.width,
      targetHeight: size.height,
    );
    final frame = await codec.getNextFrame();
    image = frame.image;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw const FormatException('无法转换图片');
    final dir = await getApplicationSupportDirectory();
    final targetDir = Directory(p.join(dir.path, 'backgrounds'));
    await targetDir.create(recursive: true);
    final destination = p.join(targetDir.path, 'custom_background.png');
    final temp = p.join(targetDir.path, 'custom_background.tmp');
    await File(temp).writeAsBytes(
      Uint8List.view(png.buffer, png.offsetInBytes, png.lengthInBytes),
      flush: true,
    );
    if (await File(destination).exists()) await File(destination).delete();
    await File(temp).rename(destination);
    return destination;
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }
}
