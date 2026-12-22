import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zylix/config/config.dart';
import 'package:zylix/config/service/app_system_service.dart';
import 'package:zylix/domain/file.dart';
import 'package:zylix/presentation/utils/compare_version.dart';

enum UpdateCheckStatus {
  updateAvailable,
  upToDate,
  notFound,
  error,
}

class UpdateCheckResult {
  final UpdateCheckStatus status;
  final String? remoteVersion;
  final FileResponse? file;

  const UpdateCheckResult({
    required this.status,
    this.remoteVersion,
    this.file,
  });
}

/// Servicio encargado de consultar versiones remotas, descargar el APK e
/// iniciar su instalación en Android.
class AppUpdateService {
  static final AppUpdateService instance = AppUpdateService();

  final Dio _dio;
  final AppSystemService _systemService;

  AppUpdateService({Dio? dio, AppSystemService? systemService})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
              sendTimeout: const Duration(seconds: 15),
            ),
          ),
      _systemService = systemService ?? AppSystemService.instance;

  Future<String?> getInstalledVersion() async {
    if (Config.API_URL.isEmpty) {
      debugPrint('ERROR: API_URL vacío, abortando...');
      return null;
    }

    final version = await _systemService.getAppVersion();
    return version?['version']?.toString();
  }

  Future<UpdateCheckResult> checkForUpdate(String currentVersion) async {
    try {
      final response = await _dio.get(
        '${Config.API_URL}/version/zylix',
        queryParameters: {'platforms': 'android'},
      );

      if (response.statusCode == 200 && response.data['data'] != null) {
        final file = FileResponse.fromJson(response.data['data']);
        final remoteVersion = file.lastVersion.isNotEmpty
            ? file.lastVersion
            : extractVersionFromName(file.name);

        if (remoteVersion.isNotEmpty &&
            compareVersions(remoteVersion, currentVersion) > 0) {
          return UpdateCheckResult(
            status: UpdateCheckStatus.updateAvailable,
            remoteVersion: remoteVersion,
            file: file,
          );
        }

        return UpdateCheckResult(
          status: UpdateCheckStatus.upToDate,
          remoteVersion: remoteVersion,
          file: file,
        );
      }

      return const UpdateCheckResult(status: UpdateCheckStatus.notFound);
    } on DioException catch (e) {
      debugPrint('Error de red/API al verificar versión: ${e.message}');
      return const UpdateCheckResult(status: UpdateCheckStatus.error);
    } catch (e) {
      debugPrint('Error al verificar versión: $e');
      return const UpdateCheckResult(status: UpdateCheckStatus.error);
    }
  }

  Future<void> downloadAndInstallApk({
    required String fileId,
    required String fileName,
    void Function(double progress)? onProgress,
  }) async {
    final directory = await getExternalStorageDirectory();
    if (directory == null) {
      throw Exception('No se pudo acceder al almacenamiento externo');
    }

    final savePath = '${directory.path}/$fileName';
    final response = await _dio.download(
      '${Config.API_URL}/download/$fileId',
      savePath,
      options: Options(method: 'GET', responseType: ResponseType.stream),
      onReceiveProgress: (received, total) {
        if (total != -1) {
          onProgress?.call(received / total);
        }
      },
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Error al descargar el APK (Status: ${response.statusCode})',
      );
    }

    await _systemService.installApk(savePath);
  }
}
