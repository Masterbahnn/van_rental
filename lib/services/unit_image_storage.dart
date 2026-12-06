import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../database/database.dart';

class UnitImageStorage {
  Future<Directory> get directory async {
    final documents = await getApplicationDocumentsDirectory();
    final images = Directory(
      '${documents.path}${Platform.pathSeparator}unit_pictures',
    );
    await images.create(recursive: true);
    return images;
  }

  Future<String> save(XFile source) async {
    final response = await DatabaseApi.uploadBytes(
      '/api/uploads/unit-image',
      await source.readAsBytes(),
      source.name,
    ) as Map<String, dynamic>;
    final url = response['url'];
    if (url is! String || !url.startsWith('https://')) {
      throw StateError('Cloudinary returned an invalid image URL.');
    }
    return url;
  }

  Future<void> deleteIfManaged(String pictureRef) async {
    final uri = Uri.tryParse(pictureRef);
    if (uri != null && uri.host.endsWith('res.cloudinary.com')) {
      await DatabaseApi.delete('/api/uploads/unit-image', {
        'pictureRef': pictureRef,
      });
      return;
    }
    if (uri != null && uri.hasScheme) return;

    final images = await directory;
    final file = File(pictureRef);
    if (file.absolute.parent.path != images.absolute.path) return;
    if (await file.exists()) await file.delete();
  }
}
