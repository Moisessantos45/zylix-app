import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:zylix/config/service/app_system_service.dart';
import 'package:zylix/config/service/native_channel.dart';

/// Servicio nativo para operaciones sobre documentos PDF.
class PdfService {
  static final PdfService instance = PdfService();

  final MethodChannel _channel;
  final AppSystemService _systemService;

  PdfService({MethodChannel? channel, AppSystemService? systemService})
    : _channel = channel ?? NativeChannel.channel,
      _systemService = systemService ?? AppSystemService.instance;

  Future<void> imgToPdf(
    List<String> imagePaths,
    String pdfName,
    String outputPdfPath,
  ) async {
    try {
      await _channel.invokeMethod('imgToPdf', {
        'imagePaths': imagePaths,
        'pdfName': pdfName,
        'outputPath': outputPdfPath,
      });
    } catch (e) {
      debugPrint('Error in imgToPdf: $e');
      throw Exception('Error converting image to PDF: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> pdfToImg(
    List<String> pdfPaths,
    String outputImagePath,
  ) async {
    try {
      await _channel.invokeMethod('pdfsToImages', {
        'pdfPaths': pdfPaths,
        'outputDirPath': outputImagePath,
      });
    } catch (e) {
      debugPrint('Error in pdfToImg: $e');
      throw Exception('Error converting PDF to image: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> mergePdfs(
    List<String> pdfPaths,
    String pdfName,
    String outputPdfPath,
  ) async {
    try {
      await _channel.invokeMethod('mergePdfs', {
        'pdfPaths': pdfPaths,
        'outputName': pdfName,
        'outputDirPath': outputPdfPath,
      });
    } catch (e) {
      debugPrint('Error in mergePdfs: $e');
      throw Exception('Error merging PDFs: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> splitPdf(
    List<String> pdfPaths,
    String outputDirPath,
    int? startPage,
    int? endPage,
    int? splitAt,
  ) async {
    try {
      await _channel.invokeMethod('splitPdfs', {
        'pdfPaths': pdfPaths,
        'outputDirPath': outputDirPath,
        'startPage': startPage,
        'endPage': endPage,
        'splitAt': splitAt,
      });
    } catch (e) {
      debugPrint('Error in splitPdf: $e');
      throw Exception('Error splitting PDF: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> optimizePdf(
    List<String> pdfPaths,
    int quality,
    String directoryPath,
  ) async {
    try {
      await _channel.invokeMethod('optimizePdfs', {
        'pdfPaths': pdfPaths,
        'quality': quality,
        'outputDirPath': directoryPath,
      });
    } catch (e) {
      debugPrint('Error in optimizePdf: $e');
      throw Exception('Error optimizing PDF: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> extractTextFromPdfs(
    List<String> pdfPaths,
    String outputDirPath,
  ) async {
    try {
      await _channel.invokeMethod('extractTextFromPdfs', {
        'pdfPaths': pdfPaths,
        'outputDirPath': outputDirPath,
      });
    } catch (e) {
      debugPrint('Error in extractTextFromPdfs: $e');
      throw Exception('Error extracting text from PDF: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> rotatePdfs(
    List<String> pdfPaths,
    String outputDirPath, {
    required int angle,
    String? pageRange,
  }) async {
    try {
      await _channel.invokeMethod('rotatePdfs', {
        'pdfPaths': pdfPaths,
        'outputDirPath': outputDirPath,
        'angle': angle,
        'pageRange': ?pageRange,
      });
    } catch (e) {
      debugPrint('Error in rotatePdfs: $e');
      throw Exception('Error rotating PDFs: $e');
    } finally {
      await _systemService.clearCache();
    }
  }

  Future<void> addWatermarkToPdfs(
    List<String> pdfPaths,
    String outputDirPath, {
    required String watermarkText,
    double opacity = 0.3,
    double fontSize = 48.0,
  }) async {
    try {
      await _channel.invokeMethod('addWatermarkToPdfs', {
        'pdfPaths': pdfPaths,
        'outputDirPath': outputDirPath,
        'watermarkText': watermarkText,
        'opacity': opacity,
        'fontSize': fontSize,
      });
    } catch (e) {
      debugPrint('Error in addWatermarkToPdfs: $e');
      throw Exception('Error adding watermark: $e');
    } finally {
      await _systemService.clearCache();
    }
  }
}
