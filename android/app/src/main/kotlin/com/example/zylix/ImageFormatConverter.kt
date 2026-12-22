package com.example.zylix

import android.content.Context
import android.graphics.Bitmap
import android.os.Build
import android.util.Log
import java.io.File
import java.io.FileOutputStream

private data class ImageFormatConfig(
    val extension: String,
    val compressFormat: Bitmap.CompressFormat,
    val quality: Int,
    val mimeType: String
)

/**
 * Convierte lotes de imágenes a un formato destino (JPEG, PNG, WEBP_LOSSY, WEBP_LOSSLESS).
 * Debe invocarse desde un hilo de IO.
 */
object ImageFormatConverter {
    private const val TAG = "ImageFormatConverter"

    private fun resolveConfig(targetFormat: String): ImageFormatConfig {
        return when (targetFormat.uppercase()) {
            "JPEG" -> ImageFormatConfig("jpg", Bitmap.CompressFormat.JPEG, 85, "image/jpeg")
            "PNG" -> ImageFormatConfig("png", Bitmap.CompressFormat.PNG, 100, "image/png")
            "WEBP_LOSSLESS" -> {
                val fmt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    Bitmap.CompressFormat.WEBP_LOSSLESS
                } else {
                    @Suppress("DEPRECATION")
                    Bitmap.CompressFormat.WEBP
                }
                ImageFormatConfig("webp", fmt, 100, "image/webp")
            }
            else -> {
                val fmt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    Bitmap.CompressFormat.WEBP_LOSSY
                } else {
                    @Suppress("DEPRECATION")
                    Bitmap.CompressFormat.WEBP
                }
                ImageFormatConfig("webp", fmt, 85, "image/webp")
            }
        }
    }

    fun convertImagesToFormat(
        context: Context,
        imagePaths: List<String>,
        outputDirPath: String,
        targetFormat: String = "WEBP_LOSSY"
    ) {
        val sortedPaths = ImageProcessor.sortedByName(context, imagePaths)
        val startIndex = ImageProcessor.getStartingIndex(context, outputDirPath, "conv_")
        val config = resolveConfig(targetFormat)

        sortedPaths.forEachIndexed { index, inputPath ->
            var bitmap: Bitmap? = null
            var tempFile: File? = null

            try {
                Log.d(TAG, "Converting: $inputPath -> $targetFormat")

                bitmap = ImageProcessor.loadBitmapFromPathSafe(context, inputPath)
                    ?: run {
                        Log.e(TAG, "Failed to load: $inputPath")
                        return@forEachIndexed
                    }

                if (bitmap.width <= 0 || bitmap.height <= 0) {
                    Log.e(TAG, "Invalid bitmap: ${bitmap.width}x${bitmap.height}")
                    return@forEachIndexed
                }

                val safeIndex = (startIndex + index).toString().padStart(3, '0')
                val fileName = "conv_${safeIndex}.${config.extension}"

                tempFile = File(
                    context.cacheDir,
                    "temp_${System.currentTimeMillis()}_${config.extension}"
                )

                FileOutputStream(tempFile).use { out ->
                    val success = bitmap.compress(config.compressFormat, config.quality, out)
                    if (!success) throw Exception("Compress failed")
                    out.flush()
                }

                val result = FileUtils.createOutputFile(
                    context,
                    outputDirPath,
                    fileName,
                    config.mimeType
                )
                if (result == null) {
                    Log.e(TAG, "No output: $fileName")
                    return@forEachIndexed
                }

                val (outputStream, outputPath) = result
                tempFile.inputStream().use { tempInput ->
                    outputStream.use { out ->
                        tempInput.copyTo(out)
                        out.flush()
                    }
                }

                Log.d(TAG, "$fileName -> $outputPath (${tempFile.length()} bytes)")
            } catch (e: Exception) {
                Log.e(TAG, "Error $inputPath: ${e.message}", e)
            } finally {
                bitmap?.recycle()
                tempFile?.deleteSafely()
            }
        }
    }
}

/** Enumeración de formatos de imagen soportados. */
enum class ImageFormat {
    JPEG,
    PNG,
    WEBP,
    HEIF
}
