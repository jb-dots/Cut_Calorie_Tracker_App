import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../services/meal_photo_service.dart';

/// Uses the Gemini key from the build when there is one, and Firebase AI
/// Logic otherwise.
final mealPhotoServiceProvider = Provider<MealPhotoService>((ref) =>
    GeminiKeyMealPhotoService.apiKey.isEmpty
        ? const GeminiMealPhotoService()
        : GeminiKeyMealPhotoService());

typedef PickedPhoto = ({Uint8List bytes, String mimeType});

/// Takes or picks a photo. Null when the user backs out.
typedef PhotoPicker = Future<PickedPhoto?> Function(ImageSource source);

final photoPickerProvider = Provider<PhotoPicker>((ref) => (source) async {
      // Small, because it is sent over the internet and the AI does not need
      // more to see a plate of food.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file == null) return null;
      return (bytes: await file.readAsBytes(), mimeType: 'image/jpeg');
    });
