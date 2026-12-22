package com.example.zylix

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import java.io.File

object ImageProcessor {
    private const val TAG = "ImageProcessor"

    private val PURE_NUMBER_REGEX = Regex("""^\d+$""")
    private val UNDERSCORE_NUMBER_REGEX = Regex("""_(\d+)""")

    private fun extractSortKey(context: Context, path: String): String {
        val rawName = UriHelper.getFileNameFromPath(context, path)
        val isDefaultFallback = rawName.startsWith("image_") &&
            rawName.substringAfter("image_").substringBeforeLast('.').all { it.isDigit() }

        val name = if (isDefaultFallback) {
            path.substringAfterLast('/')
        } else {
            rawName.substringBeforeLast('.')
        }

        if (PURE_NUMBER_REGEX.matches(name)) {
            return name.padStart(20, '0')
        }

        val allMatches = UNDERSCORE_NUMBER_REGEX.findAll(name).toList()
        if (allMatches.size >= 2) {
            return allMatches.joinToString("") { it.groupValues[1].padStart(10, '0') }
        }
        if (allMatches.size == 1) {
            return allMatches[0].groupValues[1].padStart(20, '0')
        }

        return name.lowercase()
    }

    fun sortedByName(context: Context, paths: List<String>): List<String> {
        return paths.sortedBy { extractSortKey(context, it) }
    }

    fun loadBitmapFromPath(context: Context, path: String): Bitmap? {
        return try {
            if (path.startsWith("content://")) {
                val uri = Uri.parse(path)
                context.contentResolver.openInputStream(uri)?.use { input ->
                    BitmapFactory.decodeStream(input)
                }
            } else {
                BitmapFactory.decodeFile(path)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error loading bitmap from: $path", e)
            null
        }
    }

    fun loadBitmapFromPathSafe(context: Context, path: String): Bitmap? {
        return try {
            val uri = Uri.parse(path)
            val options = BitmapFactory.Options().apply {
                inJustDecodeBounds = true
                context.contentResolver.openInputStream(uri)?.use {
                    BitmapFactory.decodeStream(it, null, this)
                }
                inJustDecodeBounds = false
                inSampleSize = calculateInSampleSize(this, 2048, 2048)
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }

            context.contentResolver.openInputStream(uri)?.use {
                BitmapFactory.decodeStream(it, null, options)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Safe load failed: $path", e)
            null
        }
    }

    fun calculateInSampleSize(options: BitmapFactory.Options, reqWidth: Int, reqHeight: Int): Int {
        val height = options.outHeight
        val width = options.outWidth
        var inSampleSize = 1

        if (height > reqHeight || width > reqWidth) {
            val halfHeight = height / 2
            val halfWidth = width / 2

            while (halfHeight / inSampleSize >= reqHeight && halfWidth / inSampleSize >= reqWidth) {
                inSampleSize *= 2
            }
        }
        return inSampleSize
    }

    internal fun getStartingIndex(context: Context, outputDirPath: String, prefix: String): Int {
        return try {
            if (outputDirPath.startsWith("content://")) {
                val uri = Uri.parse(outputDirPath)
                val docFile = androidx.documentfile.provider.DocumentFile.fromTreeUri(context, uri)
                    ?: return 0

                val existingFiles = docFile.listFiles().filter { file ->
                    file.isFile && file.name?.startsWith(prefix) == true &&
                        file.name?.substringAfter(prefix)?.contains(".") == true
                }

                if (existingFiles.isEmpty()) return 0

                val maxIndex = existingFiles.mapNotNull { file ->
                    val name = file.name?.removePrefix(prefix)?.substringBeforeLast('.')
                    name?.toIntOrNull()
                }.maxOrNull()

                (maxIndex ?: -1) + 1
            } else {
                val dir = File(outputDirPath)
                if (!dir.exists() || !dir.isDirectory) return 0

                val existingFiles = dir.listFiles { file ->
                    file.name.startsWith(prefix) && file.name.substringAfter(prefix).contains(".")
                } ?: return 0

                if (existingFiles.isEmpty()) return 0

                val maxIndex = existingFiles.mapNotNull { file ->
                    val name = file.name.removePrefix(prefix).substringBeforeLast('.')
                    name.toIntOrNull()
                }.maxOrNull()

                (maxIndex ?: -1) + 1
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error getting starting index: $outputDirPath", e)
            0
        }
    }

    fun optimizeImages(
        context: Context,
        imagePaths: List<String>,
        outputDirPath: String,
        quality: Int = 80,
        maxWidth: Int = 1920,
        maxHeight: Int = 2560
    ) {
        val sortedPaths = sortedByName(context, imagePaths)
        val startIndex = getStartingIndex(context, outputDirPath, "opt_")
        sortedPaths.forEachIndexed { index, inputPath ->
            try {
                Log.d(TAG, "Optimizing: $inputPath")

                val originalBitmap = loadBitmapFromPath(context, inputPath) ?: return@forEachIndexed

                if (originalBitmap.width <= 0 || originalBitmap.height <= 0) {
                    originalBitmap.recycle()
                    return@forEachIndexed
                }

                val scaledBitmap =
                    if (originalBitmap.width > maxWidth || originalBitmap.height > maxHeight) {
                        val scale = minOf(
                            maxWidth.toFloat() / originalBitmap.width,
                            maxHeight.toFloat() / originalBitmap.height
                        )
                        Bitmap.createScaledBitmap(
                            originalBitmap,
                            (originalBitmap.width * scale).toInt(),
                            (originalBitmap.height * scale).toInt(),
                            true
                        )
                    } else {
                        originalBitmap
                    }

                val originalName = UriHelper.getFileNameFromPath(context, inputPath)
                val ext = originalName.substringAfterLast('.', "jpg")
                val safeIndex = (startIndex + index).toString().padStart(3, '0')
                val fileName = "opt_${safeIndex}.$ext"

                val (outputStream, _) =
                    FileUtils.createOutputFile(context, outputDirPath, fileName, "image/jpeg")
                        ?: run {
                            originalBitmap.recycle()
                            if (scaledBitmap != originalBitmap) scaledBitmap.recycle()
                            return@forEachIndexed
                        }

                try {
                    outputStream.use { out ->
                        scaledBitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
                    }
                    Log.d(TAG, "Saved: $fileName")
                } finally {
                    if (scaledBitmap != originalBitmap) scaledBitmap.recycle()
                    originalBitmap.recycle()
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error optimizing image: $inputPath", e)
            }
        }
    }
}
