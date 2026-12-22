package com.example.zylix

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import java.io.ByteArrayOutputStream
import java.io.InputStream

/**
 * Carga y decodifica miniaturas de imágenes desde content:// URIs.
 */
object ThumbnailLoader {
    private const val TAG = "ThumbnailLoader"

    fun decodeThumbnail(inputStream: InputStream, maxSize: Int): Bitmap? {
        val options = BitmapFactory.Options().apply {
            inJustDecodeBounds = true
            BitmapFactory.decodeStream(inputStream, null, this)
            inputStream.reset()

            inSampleSize = ImageProcessor.calculateInSampleSize(this, maxSize, maxSize)
            inJustDecodeBounds = false
        }
        return BitmapFactory.decodeStream(inputStream, null, options)
    }

    fun loadThumbnailsBatch(
        context: Context,
        uriList: List<String>,
        configs: List<Map<String, Any>>
    ): List<List<Byte>> {
        val byteArrays = mutableListOf<ByteArray>()

        uriList.forEachIndexed { index, uriString ->
            try {
                val config = configs.getOrNull(index) ?: mapOf("maxSize" to 200, "quality" to 80)
                val maxSize = (config["maxSize"] as? Int) ?: 200
                val quality = (config["quality"] as? Int) ?: 80

                val imageUri = Uri.parse(uriString)
                val imageBytes = context.contentResolver.openInputStream(imageUri)?.use {
                    it.readBytes()
                }

                if (imageBytes != null && imageBytes.isNotEmpty()) {
                    val options = BitmapFactory.Options().apply {
                        inJustDecodeBounds = true
                        BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.size, this)
                        inSampleSize = ImageProcessor.calculateInSampleSize(this, maxSize, maxSize)
                        inJustDecodeBounds = false
                    }

                    val bitmap = BitmapFactory.decodeByteArray(
                        imageBytes,
                        0,
                        imageBytes.size,
                        options
                    )
                    if (bitmap != null) {
                        val stream = ByteArrayOutputStream()
                        bitmap.compress(Bitmap.CompressFormat.JPEG, quality, stream)
                        byteArrays.add(stream.toByteArray())
                        bitmap.recycle()
                    } else {
                        byteArrays.add(ByteArray(0))
                    }
                } else {
                    byteArrays.add(ByteArray(0))
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error loading thumbnail for $uriString", e)
                byteArrays.add(ByteArray(0))
            }
        }

        return byteArrays.map { it.toList() }
    }
}
