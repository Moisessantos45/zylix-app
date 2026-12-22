import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylix/presentation/shared/image_selection_controller.dart';

void main() {
  group('ImageSelectionController', () {
    test('addSelectedImages and removeImage notify ValueNotifier listeners', () async {
      final controller = ImageSelectionController(
        loadThumbnails: ({required uris, maxSize = 200, quality = 75}) async =>
            uris.map((_) => Uint8List.fromList([1, 2, 3])).toList(),
      );

      int pathNotifications = 0;
      int thumbNotifications = 0;
      controller.selectedFilesPaths.addListener(() => pathNotifications++);
      controller.thumbnails.addListener(() => thumbNotifications++);

      await controller.addSelectedImages(['uri://1', 'uri://2']);
      expect(controller.selectedFilesPaths.value, ['uri://1', 'uri://2']);
      expect(controller.thumbnails.value.length, 2);
      expect(pathNotifications, 1);
      expect(thumbNotifications, 1);

      await controller.loadNewImagesBatch(0);
      expect(controller.loadedCount.value, 2);

      controller.removeImage(0);
      expect(controller.selectedFilesPaths.value, ['uri://2']);
      expect(controller.thumbnails.value.length, 1);
      expect(controller.loadedCount.value, 1);
      expect(pathNotifications, 2);
      expect(thumbNotifications, 3);

      controller.dispose();
    });

    test('validateSelection checks images and directory', () async {
      final controller = ImageSelectionController();

      expect(controller.validateSelection(), 'Selecciona imágenes primero');

      await controller.addSelectedImages(['uri://1']);
      expect(controller.validateSelection(), 'Selecciona directorio de salida');

      controller.setDirectoryPath('/storage/emulated/0/Download');
      expect(controller.validateSelection(), isNull);

      controller.dispose();
    });

    test('loadNextBatch prevents concurrent duplicate requests', () async {
      int callCount = 0;
      final completer = Completer<List<Uint8List?>>();

      final controller = ImageSelectionController(
        loadThumbnails: ({required uris, maxSize = 200, quality = 75}) {
          callCount++;
          return completer.future;
        },
      );

      await controller.addSelectedImages(['uri://1', 'uri://2']);

      final firstCall = controller.loadNextBatch();
      final secondCall = controller.loadNextBatch();

      expect(callCount, 1);

      completer.complete([Uint8List.fromList([1]), Uint8List.fromList([2])]);
      await Future.wait([firstCall, secondCall]);

      expect(controller.loadedCount.value, 2);
      expect(controller.isLoadingBatch, isFalse);

      controller.dispose();
    });
  });
}
