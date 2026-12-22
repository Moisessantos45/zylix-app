import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zylix/config/service/pdf_service.dart';
import 'package:zylix/config/utils/snackbar_helper.dart';
import 'package:zylix/presentation/shared/color.dart';
import 'package:zylix/presentation/shared/grid_scroll_mixin.dart';
import 'package:zylix/presentation/widgets/widgets.dart';

class ImageToPdfScreen extends StatefulWidget {
  const ImageToPdfScreen({super.key});

  @override
  State<ImageToPdfScreen> createState() => _ImageToPdfScreenState();
}

class _ImageToPdfScreenState extends State<ImageToPdfScreen>
    with GridScrollMixin<ImageToPdfScreen> {
  TextEditingController pdfNameController = TextEditingController();
  final isProcessing = ValueNotifier<bool>(false);

  Future<void> processFiles() async {
    if (!isSelectionValid()) return;

    isProcessing.value = true;
    await Future.delayed(Duration.zero);
    try {
      await PdfService.instance.imgToPdf(
        selectedFilesPaths.value,
        pdfNameController.text.isEmpty ? 'documento' : pdfNameController.text,
        directoryPath.value,
      );

      if (mounted) {
        showGlobalSnackBar("¡PDF creado exitosamente!");

        thumbnails.value = [];
        loadedCount.value = 0;

        selectedFilesPaths.value = [];
        directoryPath.value = "";
        pdfNameController.clear();
      }
    } on PlatformException catch (e) {
      showGlobalSnackBar("Error: ${e.message}", isError: true);
    } finally {
      if (mounted) {
        isProcessing.value = false;
      }
    }
  }

  @override
  void dispose() {
    pdfNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        selectedFilesPaths,
        thumbnails,
        loadedCount,
        directoryPath,
        isProcessing,
      ]),
      builder: (context, child) {
        final value = selectedFilesPaths.value;

        return LoadingOverlay(
          isLoading: isProcessing.value,
          message: "Creating PDF...",
          child: Scaffold(
            backgroundColor: AppColor.backgroundLight,
            appBar: AppBar(
              surfaceTintColor: Colors.transparent,
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: const Text(
                "Images To PDF",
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
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        Text(
                          "Convert your photos into a single PDF document.",
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.left,
                        ),
                        const SizedBox(height: 16),
                        AnimatedSwitcher(
                            duration: Duration(milliseconds: 200),
                            child: value.isEmpty
                                ? UploadFile(
                                    key: ValueKey('upload'),
                                    subtitle:
                                        "Tap here to select JPG, PNG, or GIF files from your gallery.",
                                    onPressed: selectFiles,
                                  )
                                : FileListHeader(
                                    key: ValueKey('header'),
                                    title: "Images",
                                    amount: value.length,
                                    onPressed: () {
                                      thumbnails.value = [];
                                      loadedCount.value = 0;
                                      selectedFilesPaths.value = [];
                                    },
                                  ),
                          ),
                          if (value.isNotEmpty)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(15),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: pdfNameController,
                                decoration: InputDecoration(
                                  labelText: 'Name the PDF',
                                  suffixText: '.pdf',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                ),
                              ),
                            ),
                          const SizedBox(height: 16),
                          Expanded(
                            child: value.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.image,
                                          size: 64,
                                          color: Colors.grey.shade400,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          "Not Found Images",
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : ImageGrid(
                                    items: value,
                                    thumbnails: thumbnails.value,
                                    loadedCount: loadedCount.value,
                                    scroll: scrollController,
                                    onTap: (value) {
                                      removeImage(value);
                                    },
                                  ),
                          ),
                          const SizedBox(height: 12),
                          if (value.isNotEmpty) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: CustomOutlinedButton(
                                    getDirectoryPath: selectFiles,
                                    title: "Add more",
                                    icon: Icons.add_photo_alternate,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: CustomOutlinedButton(
                                    getDirectoryPath: getDirectoryPath,
                                    title: "Folder",
                                    icon: Icons.folder_open,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            CustomElevatedButton(
                              title: "Convert to PDF",
                              onPressed: processFiles,
                              isLoading: isProcessing,
                            ),
                          ],

                          const SizedBox(height: 20),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      );
    }
}
