import 'package:flutter/material.dart';
import 'package:zylix/config/service/app_update_service.dart';
import 'package:zylix/config/utils/snackbar_helper.dart';
import 'package:zylix/presentation/shared/color.dart';
import 'package:zylix/presentation/widgets/organisms/info_section.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  final ValueNotifier<bool> downloading = ValueNotifier(false);
  final ValueNotifier<double> downloadProgress = ValueNotifier(0.0);
  final ValueNotifier<String> versionCode = ValueNotifier('1.0.0');
  final DateTime currentDate = DateTime.now();

  Future<void> _initializeVersion() async {
    final installedVersion = await AppUpdateService.instance
        .getInstalledVersion();
    if (!mounted || installedVersion == null) return;
    versionCode.value = installedVersion;
  }

  Future<void> _checkVersion(String currentVersion) async {
    if (downloading.value) return;
    downloading.value = true;
    downloadProgress.value = 0.0;

    try {
      final result = await AppUpdateService.instance.checkForUpdate(
        currentVersion,
      );

      switch (result.status) {
        case UpdateCheckStatus.updateAvailable:
          final file = result.file;
          if (file == null) return;
          showGlobalSnackBar(
            'Nueva versión disponible (${result.remoteVersion}). Descargando...',
          );
          await AppUpdateService.instance.downloadAndInstallApk(
            fileId: file.id,
            fileName: file.name,
            onProgress: (progress) {
              if (mounted) downloadProgress.value = progress;
            },
          );
          break;
        case UpdateCheckStatus.upToDate:
          showGlobalSnackBar('Ya tienes la última versión');
          break;
        case UpdateCheckStatus.notFound:
          showGlobalSnackBar('No se encontraron actualizaciones');
          break;
        case UpdateCheckStatus.error:
          showGlobalSnackBar(
            'Error al verificar actualizaciones',
            isError: true,
          );
          break;
      }
    } catch (e) {
      debugPrint('Error al descargar el APK: $e');
      showGlobalSnackBar('Error al descargar la actualización', isError: true);
    } finally {
      if (mounted) {
        downloading.value = false;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_initializeVersion);
  }

  @override
  void dispose() {
    downloading.dispose();
    downloadProgress.dispose();
    versionCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        versionCode,
        downloading,
        downloadProgress,
      ]),
      builder: (context, child) {
        return Scaffold(
          key: scaffoldKey,
          backgroundColor: AppColor.backgroundLight,
          appBar: AppBar(
            surfaceTintColor: Colors.transparent,
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            title: const Text(
              'Zylix',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
            ),
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                double horizontalPadding = constraints.maxWidth > 800
                    ? (constraints.maxWidth - 800) / 2
                    : constraints.maxWidth * 0.05;
                if (horizontalPadding < 24) horizontalPadding = 24.0;

                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const SizedBox(height: 24),
                              Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColor.primaryColor,
                                      AppColor.primaryColor.withAlpha(128),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColor.primaryColor.withAlpha(
                                        30,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.rocket_launch,
                                  size: 48,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'Zylix',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColor.primaryColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColor.primaryColor.withAlpha(77),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  'Versión ${versionCode.value}',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'La aplicación Zylix es una herramienta innovadora diseñada para optimizar y simplificar la gestión de documentos PDF. Con una interfaz intuitiva y funcionalidades avanzadas, Zylix permite a los usuarios dividir, fusionar, comprimir y convertir archivos PDF de manera eficiente. Ya sea para uso personal o profesional, Zylix ofrece una solución completa para todas las necesidades relacionadas con documentos PDF.',
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 20),
                              InfoSection(
                                title: 'Información',
                                items: [
                                  InfoItem(
                                    icon: Icons.info_outline,
                                    title: 'Versión',
                                    value: '${versionCode.value} (Build 7)',
                                  ),
                                  InfoItem(
                                    icon: Icons.code,
                                    title: 'Framework',
                                    value: 'Flutter 3.x',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              InfoSection(
                                title: 'Desarrollador',
                                items: [
                                  InfoItem(
                                    icon: Icons.person_outline,
                                    title: 'Creado por',
                                    value: 'Moises santos',
                                  ),
                                  InfoItem(
                                    icon: Icons.email_outlined,
                                    title: 'Contacto',
                                    value: 'moisessantoshdz45@gmail.com',
                                  ),
                                  InfoItem(
                                    icon: Icons.public,
                                    title: 'Sitio web',
                                    value: 'https://portafolio.mmabitec.uk',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              InfoSection(
                                title: 'Legal',
                                items: [
                                  InfoItem(
                                    icon: Icons.gavel,
                                    title: 'Licencia',
                                    value: 'MIT License',
                                    isLink: true,
                                  ),
                                  InfoItem(
                                    icon: Icons.security,
                                    title: 'Política de privacidad',
                                    value: 'Ver documento',
                                    isLink: true,
                                  ),
                                  InfoItem(
                                    icon: Icons.description,
                                    title: 'Términos de uso',
                                    value: 'Ver documento',
                                    isLink: true,
                                    isLast: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 32),
                              Container(
                                width: double.infinity,
                                height: 56,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColor.primaryColor,
                                      AppColor.primaryColor.withAlpha(200),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColor.primaryColor.withAlpha(
                                        30,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: AbsorbPointer(
                                  absorbing: downloading.value,
                                  child: ElevatedButton(
                                    onPressed: downloading.value
                                        ? null
                                        : () =>
                                              _checkVersion(versionCode.value),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        downloading.value
                                            ? const SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                      color: Colors.white,
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.system_update_alt,
                                                color: Colors.white,
                                                size: 22,
                                              ),
                                        const SizedBox(width: 12),
                                        Text(
                                          downloading.value
                                              ? 'Descargando... ${(downloadProgress.value * 100).toStringAsFixed(0)}%'
                                              : 'Buscar Actualizaciones',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 32),
                              Text(
                                '© ${currentDate.year} Zylix. Todos los derechos reservados.',
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 32),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
