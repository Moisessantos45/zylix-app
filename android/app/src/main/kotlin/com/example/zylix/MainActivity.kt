package com.example.zylix

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.example.zylix/channel"
    }

    private val versionManager by lazy { AppVersionManager(this) }
    private val appSystemHandler by lazy { AppSystemChannelHandler(this, versionManager) }
    private val filePickerHandler by lazy { FilePickerChannelHandler(this) }
    private val imageHandler by lazy { ImageChannelHandler(this) }
    private val pdfHandler by lazy { PdfChannelHandler(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                val handled =
                    appSystemHandler.handle(call, result) ||
                        filePickerHandler.handle(call, result) ||
                        imageHandler.handle(call, result) ||
                        pdfHandler.handle(call, result)

                if (!handled) {
                    result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        filePickerHandler.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        super.onDestroy()
        appSystemHandler.clearAppCache()
    }
}
