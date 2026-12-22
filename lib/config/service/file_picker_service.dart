import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:zylix/config/service/native_channel.dart';

/// Servicio para selección de archivos/carpetas, lectura de URIs y escaneo de
/// documentos mediante la plataforma nativa.
class FilePickerService {
  static final FilePickerService instance = FilePickerService();

  final MethodChannel _channel;

  FilePickerService({MethodChannel? channel})
    : _channel = channel ?? NativeChannel.channel;

  Future<Uint8List> getBytesFromUri(String uriString) async {
    try {
      final result = await _channel.invokeMethod('getBytesFromUri', {
        'uri': uriString,
      });
      return result as Uint8List;
    } catch (e) {
      throw Exception('Error leyendo URI: $e');
    }
  }

  Future<List<String>> pickMultipleImages() async {
    try {
      final List<dynamic>? result = await _channel.invokeMethod(
        'pickMultipleImages',
      );
      return result?.cast<String>() ?? [];
    } catch (e) {
      debugPrint('Error picking images: $e');
      return [];
    }
  }

  Future<List<String>> pickMultiplePdfs() async {
    try {
      final List<dynamic>? result = await _channel.invokeMethod(
        'pickMultiplePDFs',
      );
      return result?.cast<String>() ?? [];
    } catch (e) {
      debugPrint('Error picking PDFs: $e');
      return [];
    }
  }

  Future<String?> pickFolder() async {
    try {
      return await _channel.invokeMethod<String>('pickFolder');
    } catch (e) {
      debugPrint('Error picking folder: $e');
      return null;
    }
  }

  Future<List<String>> getFileNamesBatch(List<String> listPaths) async {
    try {
      final List<dynamic> response = await _channel.invokeMethod(
        'getFileNamesBatch',
        {'uris': listPaths},
      );
      return List<String>.from(response);
    } catch (e) {
      debugPrint('Error getting file names batch: $e');
      return [];
    }
  }

  Future<void> copyUriToDirectory(
    String sourceUri,
    String outputDirPath,
    String fileName,
  ) async {
    try {
      await _channel.invokeMethod('copyUriToDirectory', {
        'sourceUri': sourceUri,
        'outputDirPath': outputDirPath,
        'fileName': fileName,
      });
    } catch (e) {
      debugPrint('Error in copyUriToDirectory: $e');
      throw Exception('Error copying file: $e');
    }
  }

  Future<Map<String, dynamic>?> scanDocument() async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>(
        'startDocumentScanner',
      );
    } catch (e) {
      debugPrint('Error in scanDocument: $e');
      throw Exception('Error starting document scanner: $e');
    }
  }
}
