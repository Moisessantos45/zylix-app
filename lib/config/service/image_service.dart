import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:zylix/config/service/app_system_service.dart';
import 'package:zylix/config/service/native_channel.dart';

/// Servicio nativo para procesamiento de imágenes (optimización, conversión de
/// formato y eliminación de fondo).
class ImageService {
  static final ImageService instance = ImageService();

  final MethodChannel _channel;
  final AppSystemService _systemService;

  ImageService({MethodChannel? channel, AppSystemService? systemService})
    : _channel = channel ?? NativeChannel.channel,
      _systemService = systemService ?? AppSystemService.instance;

  Future<void> optimizeImage(
    List<String> imagePaths,
    int quality,
    String outputImagePath,
  ) async {
    try {
      await _channel.invokeMethod('optimizeImages', {
        'imagePaths': imagePaths,
        'quality': quality,
        'outputDirPath': outputImagePath,
      });
    } catch (e) {
      debugPrint('Error in optimizeImage: $e');
      throw Exception('Error optimizing image: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> convertImgFormat(
    List<String> imagePaths,
    String format,
    String outputImagePath,
  ) async {
    try {
      await _channel.invokeMethod('convertImagesToFormat', {
        'imagePaths': imagePaths,
        'targetFormat': format,
        'outputDirPath': outputImagePath,
      });
    } catch (e) {
      debugPrint('Error in convertImgFormat: $e');
      throw Exception('Error converting image format: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> removeImageBackground(
    List<String> imagePaths,
    String outputDirPath,
  ) async {
    try {
      await _channel.invokeMethod('removeImageBackground', {
        'imagePaths': imagePaths,
        'outputDirPath': outputDirPath,
      });
    } catch (e) {
      debugPrint('Error in removeImageBackground: $e');
      throw Exception('Error removing background from images: $e');
    } finally {
      await _systemService.clearCache();
    }
  }
}
