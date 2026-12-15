// Makes the logo and icon images from assets/icon/original.jpeg.
//
// Run from cut_app, then update the app icons:
//   dart run tool/build_logo.dart
//   dart run flutter_launcher_icons
//
// ignore_for_file: avoid_print, depend_on_referenced_packages

import 'dart:io';

import 'package:image/image.dart';

/// The app's accent and background colors.
final _green = ColorRgb8(0xC8, 0xF1, 0x35);
final _background = ColorRgb8(0x0E, 0x0E, 0x0E);

void main() {
  final original =
      decodeJpg(File('assets/icon/original.jpeg').readAsBytesSync())!;

  // Inside the app: no margin, transparent.
  _save('assets/logo/cut_logo.png', _cutOut(original, 480));
  // Icons need room around them, as phones crop them to a circle.
  final icon = _cutOut(original, 680);
  _save('assets/icon/foreground.png', icon);
  _save(
    'assets/icon/icon.png',
    compositeImage(
      Image(width: icon.width, height: icon.height)..clear(_background),
      icon,
    ),
  );
}

/// The middle [size] pixels, with the dark background made transparent.
Image _cutOut(Image original, int size) {
  final left = (original.width - size) ~/ 2;
  final top = (original.height - size) ~/ 2;
  final result = Image(width: size, height: size, numChannels: 4);
  for (final pixel in result) {
    // Green runs from about 15 (background) to 240 (logo). The range is cut a
    // little short on both ends to drop JPEG noise.
    final green = original.getPixel(pixel.x + left, pixel.y + top).g;
    final alpha = ((green - 30) / (225 - 30)).clamp(0.0, 1.0);
    pixel.setRgba(_green.r, _green.g, _green.b, (alpha * 255).round());
  }
  return result;
}

void _save(String path, Image image) {
  File(path).writeAsBytesSync(encodePng(image));
  print('$path ${image.width}x${image.height}');
}
