import 'dart:async';

import 'package:flutter/material.dart';

/// The logo, cropped to a square (the image itself has wide empty margins).
class CutLogo extends StatelessWidget {
  static const _image =
      AssetImage('assets/logo/Gemini_Generated_Image_nd1wcund1wcund1w.png');

  final double size;

  const CutLogo({super.key, required this.size});

  /// Completes once the logo can be drawn right away.
  static Future<void> preload() {
    final done = Completer<void>();
    _image.resolve(ImageConfiguration.empty).addListener(
          ImageStreamListener(
            (image, _) {
              image.dispose();
              if (!done.isCompleted) done.complete();
            },
            onError: (_, __) {
              if (!done.isCompleted) done.complete();
            },
          ),
        );
    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: _image,
      width: size,
      height: size,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
  }
}
