import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:zylix/config/service/file_picker_service.dart';
import 'package:zylix/presentation/shared/image_selection_controller.dart';

mixin GridScrollMixin<T extends StatefulWidget> on State<T> {
  late ScrollController scrollController;
  late final ImageSelectionController selectionController;

  ValueNotifier<String> get directoryPath => selectionController.directoryPath;
  ValueNotifier<List<String>> get selectedFilesPaths =>
      selectionController.selectedFilesPaths;
  ValueNotifier<List<Uint8List?>> get thumbnails =>
      selectionController.thumbnails;
  ValueNotifier<int> get loadedCount => selectionController.loadedCount;

  static const int batchSize = ImageSelectionController.batchSize;

  void _initScrollController() {
    scrollController = ScrollController();
    scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;
    if (scrollController.position.pixels >
        scrollController.position.maxScrollExtent - 500) {
      selectionController.loadNextBatch();
    }
  }

  Future<void> selectFiles() async {
    final images = await FilePickerService.instance.pickMultipleImages();
    debugPrint('Imágenes seleccionadas: $images');

    if (images.isEmpty || !mounted) return;

    final previousCount = await selectionController.addSelectedImages(images);
    if (previousCount == null || !mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        selectionController.loadNewImagesBatch(previousCount);
      }
    });
  }

  Future<void> getDirectoryPath() async {
    final directory = await FilePickerService.instance.pickFolder();
    if (directory == null || !mounted) return;

    debugPrint('Directorio seleccionado: $directory');
    selectionController.setDirectoryPath(directory);
  }

  bool isSelectionValid() {
    final error = selectionController.validateSelection();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
      return false;
    }
    return true;
  }

  Future<void> loadNextBatch() => selectionController.loadNextBatch();

  Future<void> loadNewImagesBatch(int startIndex) =>
      selectionController.loadNewImagesBatch(startIndex);

  void removeImage(int index) => selectionController.removeImage(index);

  void scrollToTop() => scrollController.animateTo(
    0,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  @override
  void initState() {
    super.initState();
    selectionController = ImageSelectionController();
    _initScrollController();
  }

  @override
  void dispose() {
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    selectionController.dispose();
    super.dispose();
  }
}
