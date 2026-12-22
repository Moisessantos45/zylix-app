import 'package:flutter/foundation.dart';
import 'package:zylix/config/service/custom_content_image_provider.dart';

typedef PickImagesCallback = Future<List<String>> Function();
typedef PickFolderCallback = Future<String?> Function();
typedef LoadThumbnailsCallback = Future<List<Uint8List?>> Function({
  required List<String> uris,
  int maxSize,
  int quality,
});

/// Controlador desacoplado de la UI para selección de imágenes, directorio y
/// carga paginada de miniaturas.
class ImageSelectionController {
  static const int batchSize = 20;

  final ValueNotifier<String> directoryPath = ValueNotifier<String>('');
  final ValueNotifier<List<String>> selectedFilesPaths =
      ValueNotifier<List<String>>([]);
  final ValueNotifier<List<Uint8List?>> thumbnails =
      ValueNotifier<List<Uint8List?>>([]);
  final ValueNotifier<int> loadedCount = ValueNotifier<int>(0);

  final LoadThumbnailsCallback _loadThumbnails;
  bool _isLoadingBatch = false;
  bool _disposed = false;

  ImageSelectionController({LoadThumbnailsCallback? loadThumbnails})
    : _loadThumbnails =
          loadThumbnails ?? ContentUriImageProvider.loadThumbnailsBatch;

  bool get isLoadingBatch => _isLoadingBatch;

  /// Agrega imágenes seleccionadas y dispara la carga de sus miniaturas.
  Future<int?> addSelectedImages(List<String> images) async {
    if (images.isEmpty || _disposed) return null;

    final previousCount = selectedFilesPaths.value.length;
    selectedFilesPaths.value = [...selectedFilesPaths.value, ...images];
    thumbnails.value = [
      ...thumbnails.value,
      ...List<Uint8List?>.filled(images.length, null),
    ];

    return previousCount;
  }

  void setDirectoryPath(String? directory) {
    if (directory == null || _disposed) return;
    directoryPath.value = directory;
  }

  /// Valida el estado actual y devuelve un mensaje de error si falta algo, o
  /// `null` si la selección es válida.
  String? validateSelection() {
    if (selectedFilesPaths.value.isEmpty) {
      return 'Selecciona imágenes primero';
    }
    if (directoryPath.value.isEmpty) {
      return 'Selecciona directorio de salida';
    }
    return null;
  }

  /// Carga el siguiente lote de miniaturas evitando llamadas concurrentes.
  Future<void> loadNextBatch() async {
    if (_isLoadingBatch || _disposed) return;

    final start = loadedCount.value;
    final total = selectedFilesPaths.value.length;
    final end = (start + batchSize).clamp(0, total);

    if (start >= total || start >= end) return;

    _isLoadingBatch = true;
    try {
      final batchUris = selectedFilesPaths.value.sublist(start, end);
      final batchBytes = await _loadThumbnails(
        uris: batchUris,
        maxSize: 200,
        quality: 75,
      );

      if (_disposed) return;

      final updated = List<Uint8List?>.from(thumbnails.value);
      for (int i = 0; i < batchBytes.length && (start + i) < updated.length; i++) {
        updated[start + i] = batchBytes[i];
      }
      thumbnails.value = updated;
      loadedCount.value = end.clamp(0, selectedFilesPaths.value.length);
    } finally {
      _isLoadingBatch = false;
    }
  }

  /// Carga miniaturas para imágenes recién agregadas desde [startIndex].
  Future<void> loadNewImagesBatch(int startIndex) async {
    if (_disposed) return;
    int current = startIndex;

    while (!_disposed && current < selectedFilesPaths.value.length) {
      final end = (current + batchSize).clamp(
        0,
        selectedFilesPaths.value.length,
      );
      if (current >= end) break;

      final batchUris = selectedFilesPaths.value.sublist(current, end);
      final batchBytes = await _loadThumbnails(
        uris: batchUris,
        maxSize: 200,
        quality: 75,
      );

      if (_disposed) return;

      final updated = List<Uint8List?>.from(thumbnails.value);
      for (int i = 0; i < batchBytes.length && (current + i) < updated.length; i++) {
        updated[current + i] = batchBytes[i];
      }
      thumbnails.value = updated;
      loadedCount.value = end.clamp(0, selectedFilesPaths.value.length);
      current = end;
    }
  }

  /// Elimina una imagen por índice reasignando listas inmutables para que
  /// [ValueNotifier] notifique correctamente a la UI.
  void removeImage(int index) {
    if (_disposed || index < 0 || index >= selectedFilesPaths.value.length) {
      return;
    }

    final updatedPaths = List<String>.from(selectedFilesPaths.value)
      ..removeAt(index);
    final updatedThumbs = List<Uint8List?>.from(thumbnails.value);
    if (index < updatedThumbs.length) {
      updatedThumbs.removeAt(index);
    }

    selectedFilesPaths.value = updatedPaths;
    thumbnails.value = updatedThumbs;

    if (index < loadedCount.value) {
      loadedCount.value = (loadedCount.value - 1).clamp(0, updatedPaths.length);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    directoryPath.dispose();
    selectedFilesPaths.dispose();
    thumbnails.dispose();
    loadedCount.dispose();
  }
}
