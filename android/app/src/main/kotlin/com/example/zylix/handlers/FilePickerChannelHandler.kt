package com.example.zylix

import android.app.Activity
import android.content.Intent
import android.content.IntentSender
import android.net.Uri
import android.util.Log
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Handler para selección de archivos/carpetas, escáner MLKit y operaciones sobre URIs.
 */
class FilePickerChannelHandler(private val activity: Activity) {
    private val tag = "FilePickerHandler"

    companion object {
        private const val PICK_IMAGES = 1001
        private const val PICK_PDFS = 1002
        private const val PICK_FOLDER = 1003
        private const val SCAN_DOCUMENT = 1004
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingRequestCode: Int? = null

    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "pickMultipleImages" -> startPendingActivity(PICK_IMAGES, result) {
                pickMultipleImagesFromGallery()
            }
            "pickMultiplePDFs" -> startPendingActivity(PICK_PDFS, result) {
                pickMultiplePDFsFromStorage()
            }
            "pickFolder" -> startPendingActivity(PICK_FOLDER, result) {
                pickFolder()
            }
            "startDocumentScanner" -> startPendingActivity(SCAN_DOCUMENT, result) {
                startDocumentScanner()
            }
            "getBytesFromUri" -> {
                val uriString = call.argument<String>("uri")
                val bytes = UriHelper.getBytesFromUri(activity, uriString)
                result.success(bytes)
            }
            "getFileNamesBatch" -> getFileNamesBatch(call, result)
            "copyUriToDirectory" -> copyUriToDirectory(call, result)
            else -> return false
        }
        return true
    }

    private fun startPendingActivity(
        requestCode: Int,
        result: MethodChannel.Result,
        launcher: () -> Unit
    ) {
        if (pendingResult != null) {
            result.error("ALREADY_ACTIVE", "Ya hay una operación de selección en curso", null)
            return
        }
        pendingResult = result
        pendingRequestCode = requestCode
        launcher()
    }

    private fun clearPending() {
        pendingResult = null
        pendingRequestCode = null
    }

    private fun startDocumentScanner() {
        val options = GmsDocumentScannerOptions.Builder()
            .setGalleryImportAllowed(true)
            .setPageLimit(50)
            .setResultFormats(
                GmsDocumentScannerOptions.RESULT_FORMAT_JPEG,
                GmsDocumentScannerOptions.RESULT_FORMAT_PDF
            )
            .setScannerMode(GmsDocumentScannerOptions.SCANNER_MODE_FULL)
            .build()

        val scanner = GmsDocumentScanning.getClient(options)
        scanner.getStartScanIntent(activity)
            .addOnSuccessListener { intentSender ->
                try {
                    activity.startIntentSenderForResult(
                        intentSender,
                        SCAN_DOCUMENT,
                        null, 0, 0, 0
                    )
                } catch (e: IntentSender.SendIntentException) {
                    Log.e(tag, "Error launching document scanner", e)
                    pendingResult?.error("SCANNER_ERROR", e.message ?: "SendIntentException", null)
                    clearPending()
                }
            }
            .addOnFailureListener { e ->
                Log.e(tag, "Scanner not available", e)
                pendingResult?.error("SCANNER_UNAVAILABLE", e.message ?: "Scanner unavailable", null)
                clearPending()
            }
    }

    private fun pickMultipleImagesFromGallery() {
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            type = "image/*"
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        activity.startActivityForResult(
            Intent.createChooser(intent, "Seleccionar imágenes"),
            PICK_IMAGES
        )
    }

    private fun pickMultiplePDFsFromStorage() {
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            type = "application/pdf"
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        activity.startActivityForResult(
            Intent.createChooser(intent, "Seleccionar PDFs"),
            PICK_PDFS
        )
    }

    private fun pickFolder() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        activity.startActivityForResult(intent, PICK_FOLDER)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        val result = pendingResult
        val expectedCode = pendingRequestCode

        if (result == null || expectedCode == null || requestCode != expectedCode) {
            return false
        }

        when (requestCode) {
            PICK_IMAGES, PICK_PDFS -> {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val uris = mutableListOf<String>()
                    val clipData = data.clipData
                    if (clipData != null) {
                        for (i in 0 until clipData.itemCount) {
                            uris.add(clipData.getItemAt(i).uri.toString())
                        }
                    } else {
                        data.data?.let { uris.add(it.toString()) }
                    }
                    result.success(uris)
                } else {
                    result.success(emptyList<String>())
                }
            }
            SCAN_DOCUMENT -> {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val scanResult = GmsDocumentScanningResult.fromActivityResultIntent(data)
                    val imageUris = scanResult?.pages?.map { it.imageUri.toString() } ?: emptyList()
                    val pdfUri = scanResult?.pdf?.uri?.toString()
                    val pageCount = scanResult?.pdf?.pageCount ?: 0
                    result.success(
                        mapOf(
                            "imageUris" to imageUris,
                            "pdfUri" to pdfUri,
                            "pageCount" to pageCount
                        )
                    )
                } else {
                    result.success(null)
                }
            }
            PICK_FOLDER -> {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val folderUri: Uri? = data.data
                    if (folderUri != null) {
                        activity.contentResolver.takePersistableUriPermission(
                            folderUri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )
                        result.success(folderUri.toString())
                    } else {
                        result.success(null)
                    }
                } else {
                    result.success(null)
                }
            }
        }

        clearPending()
        return true
    }

    private fun getFileNamesBatch(call: MethodCall, result: MethodChannel.Result) {
        val uriList = call.argument<List<String>>("uris") ?: emptyList()
        val fileNames = mutableListOf<String>()

        try {
            uriList.forEachIndexed { index, uriString ->
                try {
                    val pdfUri = Uri.parse(uriString)
                    fileNames.add(UriHelper.getPDFFileName(activity, pdfUri))
                } catch (e: Exception) {
                    Log.w(tag, "Error getting name for URI: $uriString", e)
                    fileNames.add("document_${index + 1}.pdf")
                }
            }
            result.success(fileNames)
        } catch (e: Exception) {
            Log.e(tag, "PDF names error", e)
            result.error("NAMES_ERROR", e.message, null)
        }
    }

    private fun copyUriToDirectory(call: MethodCall, result: MethodChannel.Result) {
        val sourceUri = call.argument<String>("sourceUri")
        val outputDirPath = call.argument<String>("outputDirPath")
        val fileName = call.argument<String>("fileName")

        if (sourceUri == null || outputDirPath == null || fileName == null) {
            result.error("INVALID_ARGUMENT", "Missing arguments", null)
            return
        }

        CoroutineScope(Dispatchers.IO).launch {
            try {
                val uri = Uri.parse(sourceUri)
                val inputStream = activity.contentResolver.openInputStream(uri)
                    ?: throw Exception("Cannot open stream for $sourceUri")
                val mimeType = if (fileName.endsWith(".pdf")) "application/pdf" else "image/jpeg"
                val (outputStream, _) = FileUtils.createOutputFile(
                    activity,
                    outputDirPath,
                    fileName,
                    mimeType
                ) ?: throw Exception("Cannot create output file")

                inputStream.use { inp -> outputStream.use { out -> inp.copyTo(out) } }
                withContext(Dispatchers.Main) { result.success(null) }
            } catch (e: Exception) {
                Log.e(tag, "Error in copyUriToDirectory", e)
                withContext(Dispatchers.Main) {
                    result.error("COPY_ERROR", e.message ?: "Unknown error", null)
                }
            }
        }
    }
}
