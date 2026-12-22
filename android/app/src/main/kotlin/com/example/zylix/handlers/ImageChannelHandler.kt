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
 * Handler para procesamiento de imágenes (miniaturas, optimización, conversión y borrado de fondo).
 */
class ImageChannelHandler(private val context: Context) {
    private val tag = "ImageChannelHandler"

    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "loadThumbnailsBatch" -> {
                val uriList = call.argument<List<String>>("uris") ?: emptyList()
                val configs = call.argument<List<Map<String, Any>>>("configs")
                    ?: uriList.map { mapOf("maxSize" to 200, "quality" to 80) }

                CoroutineScope(Dispatchers.IO).launch {
                    val thumbnails = ThumbnailLoader.loadThumbnailsBatch(context, uriList, configs)
                    withContext(Dispatchers.Main) {
                        result.success(thumbnails)
                    }
                }
            }
            "optimizeImages" -> {
                val imagePaths = call.argument<List<String>>("imagePaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                val quality = call.argument<Int>("quality") ?: 80
                val maxWidth = call.argument<Int>("maxWidth") ?: 1920
                val maxHeight = call.argument<Int>("maxHeight") ?: 2560
                runIo(result, imagePaths, outputDirPath, "optimizeImages") { paths, outDir ->
                    ImageProcessor.optimizeImages(context, paths, outDir, quality, maxWidth, maxHeight)
                }
            }
            "convertImagesToFormat" -> {
                val imagePaths = call.argument<List<String>>("imagePaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                val targetFormat = call.argument<String>("targetFormat") ?: "WEBP_LOSSY"
                runIo(result, imagePaths, outputDirPath, "convertImagesToFormat") { paths, outDir ->
                    ImageFormatConverter.convertImagesToFormat(context, paths, outDir, targetFormat)
                }
            }
            "removeImageBackground" -> {
                val imagePaths = call.argument<List<String>>("imagePaths")
                val outputDirPath = call.argument<String>("outputDirPath")
                if (imagePaths != null && outputDirPath != null) {
                    CoroutineScope(Dispatchers.Main).launch {
                        try {
                            ImageBgRemoverProcessor.removeBackground(context, imagePaths, outputDirPath)
                            result.success(null)
                        } catch (e: Exception) {
                            Log.e(tag, "Error in removeImageBackground", e)
                            result.error("IMG_ERROR", e.message ?: "Unknown error", null)
                        }
                    }
                } else {
                    result.error("INVALID_ARGUMENT", "Image paths or output dir path is null", null)
                }
            }
            else -> return false
        }
        return true
    }

    private fun runIo(
        result: MethodChannel.Result,
        imagePaths: List<String>?,
        outputDirPath: String?,
        action: String,
        block: (List<String>, String) -> Unit
    ) {
        if (imagePaths == null || outputDirPath == null) {
            result.error("INVALID_ARGUMENT", "Image paths or output dir path is null", null)
            return
        }
        CoroutineScope(Dispatchers.IO).launch {
            try {
                block(imagePaths, outputDirPath)
                withContext(Dispatchers.Main) { result.success(null) }
            } catch (e: Exception) {
                Log.e(tag, "Error in $action", e)
                withContext(Dispatchers.Main) {
                    result.error("IMG_ERROR", e.message ?: "Unknown error", null)
                }
            }
        }
    }
}
