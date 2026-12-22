package com.example.zylix

import android.content.Context
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Handler para todas las operaciones sobre documentos PDF.
 */
class PdfChannelHandler(private val context: Context) {
    private val tag = "PdfChannelHandler"

    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "imgToPdf" -> {
                val imagePaths = call.argument<List<String>>("imagePaths")
                val pdfName = call.argument<String>("pdfName") ?: "output"
                val outputPath = call.argument<String>("outputPath")
                runIo(result, imagePaths, outputPath, "imgToPdf") { paths, outDir ->
                    PdfProcessor.imgToPdf(context, paths, pdfName, outDir)
                }
            }
            "pdfsToImages" -> {
                val pdfPaths = call.argument<List<String>>("pdfPaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                runIo(result, pdfPaths, outputDirPath, "pdfsToImages") { paths, outDir ->
                    PdfProcessor.pdfsToImages(context, paths, outDir)
                }
            }
            "mergePdfs" -> {
                val pdfPaths = call.argument<List<String>>("pdfPaths")
                val outputName = call.argument<String>("outputName") ?: "output"
                val outputDirPath = call.argument<String>("outputDirPath")
                runIo(result, pdfPaths, outputDirPath, "mergePdfs") { paths, outDir ->
                    PdfProcessor.mergePdfs(context, paths, outputName, outDir)
                }
            }
            "optimizePdfs", "optimizePdfPdf" -> {
                val pdfPaths = call.argument<List<String>>("pdfPaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                val quality = call.argument<Int>("quality") ?: 75
                runIo(result, pdfPaths, outputDirPath, "optimizePdfs") { paths, outDir ->
                    PdfProcessor.optimizePdfs(context, paths, outDir, quality)
                }
            }
            "splitPdfs" -> {
                val pdfPaths = call.argument<List<String>>("pdfPaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                val startPage = call.argument<Int>("startPage") ?: 1
                val endPage = call.argument<Int>("endPage") ?: -1
                val splitAt = call.argument<Int>("splitAt") ?: 1
                runIo(result, pdfPaths, outputDirPath, "splitPdfs") { paths, outDir ->
                    PdfProcessor.splitPdfs(context, paths, outDir, startPage, endPage, splitAt)
                }
            }
            "extractTextFromPdfs" -> {
                val pdfPaths = call.argument<List<String>>("pdfPaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                runIo(result, pdfPaths, outputDirPath, "extractTextFromPdfs") { paths, outDir ->
                    PdfTextExtractorProcessor.extractTextFromPdfs(context, paths, outDir)
                }
            }
            "rotatePdfs" -> {
                val pdfPaths = call.argument<List<String>>("pdfPaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                val angle = call.argument<Int>("angle") ?: 90
                val pageRange = call.argument<String>("pageRange")
                runSuspendMain(result, pdfPaths, outputDirPath, "rotatePdfs") { paths, outDir ->
                    PdfRotateProcessor.rotatePdfs(context, paths, outDir, angle, pageRange)
                }
            }
            "addWatermarkToPdfs" -> {
                val pdfPaths = call.argument<List<String>>("pdfPaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                val watermarkText = call.argument<String>("watermarkText") ?: "CONFIDENTIAL"
                val opacity = (call.argument<Double>("opacity") ?: 0.3).toFloat()
                val fontSize = (call.argument<Double>("fontSize") ?: 48.0).toFloat()
                runSuspendMain(result, pdfPaths, outputDirPath, "addWatermarkToPdfs") { paths, outDir ->
                    PdfWatermarkProcessor.addWatermark(
                        context,
                        paths,
                        outDir,
                        watermarkText,
                        opacity,
                        fontSize
                    )
                }
            }
            else -> return false
        }
        return true
    }

    private fun runIo(
        result: MethodChannel.Result,
        paths: List<String>?,
        outputDirPath: String?,
        action: String,
        block: suspend (List<String>, String) -> Unit
    ) {
        if (paths == null || outputDirPath == null) {
            result.error("INVALID_ARGUMENT", "Paths or output dir path is null", null)
            return
        }
        CoroutineScope(Dispatchers.IO).launch {
            try {
                block(paths, outputDirPath)
                withContext(Dispatchers.Main) { result.success(null) }
            } catch (e: Exception) {
                Log.e(tag, "Error in $action", e)
                withContext(Dispatchers.Main) {
                    result.error("PDF_ERROR", e.message ?: "Unknown error", null)
                }
            }
        }
    }

    private fun runSuspendMain(
        result: MethodChannel.Result,
        paths: List<String>?,
        outputDirPath: String?,
        action: String,
        block: suspend (List<String>, String) -> Unit
    ) {
        if (paths == null || outputDirPath == null) {
            result.error("INVALID_ARGUMENT", "Paths or output dir path is null", null)
            return
        }
        CoroutineScope(Dispatchers.Main).launch {
            try {
                block(paths, outputDirPath)
                result.success(null)
            } catch (e: Exception) {
                Log.e(tag, "Error in $action", e)
                result.error("PDF_ERROR", e.message ?: "Unknown error", null)
            }
        }
    }
}
