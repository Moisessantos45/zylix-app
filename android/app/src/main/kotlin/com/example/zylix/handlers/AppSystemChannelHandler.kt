package com.example.zylix

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.core.content.FileProvider
import com.jakewharton.processphoenix.ProcessPhoenix
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Handler para operaciones del sistema: versión, preferencias, caché, APK y notificaciones.
 */
class AppSystemChannelHandler(
    private val activity: Activity,
    private val versionManager: AppVersionManager
) {
    private val tag = "AppSystemHandler"

    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "installApk" -> {
                val filePath = call.argument<String>("filePath")
                if (!filePath.isNullOrEmpty()) {
                    installApk(filePath)
                    result.success(null)
                } else {
                    result.error("INVALID_ARGUMENT", "File path is null or empty", null)
                }
            }
            "getAppVersion", "get-app-version" -> {
                when (val updateInfo = versionManager.checkForUpdate()) {
                    is UpdateInfo.FirstInstall -> result.success(
                        mapOf(
                            "status" to "first_install",
                            "version" to updateInfo.version,
                            "versionCode" to updateInfo.versionCode
                        )
                    )
                    is UpdateInfo.Updated -> result.success(
                        mapOf(
                            "status" to "updated",
                            "version" to updateInfo.version,
                            "versionCode" to updateInfo.versionCode,
                            "oldVersionCode" to updateInfo.oldVersionCode
                        )
                    )
                    is UpdateInfo.SameVersion -> result.success(
                        mapOf(
                            "status" to "same_version",
                            "version" to updateInfo.version,
                            "versionCode" to updateInfo.versionCode
                        )
                    )
                }
            }
            "restartApp", "restart_app" -> {
                ProcessPhoenix.triggerRebirth(activity.applicationContext)
                result.success(null)
            }
            "saveKeyValue", "save-key-value" -> {
                val key = call.argument<String>("key")
                val value = call.argument<Boolean>("value")
                if (!key.isNullOrEmpty() && value != null) {
                    val sharedPref = activity.getSharedPreferences("zylix", Context.MODE_PRIVATE)
                    sharedPref.edit().putBoolean(key, value).apply()
                    result.success(null)
                } else {
                    result.error("INVALID_ARGUMENT", "Key or boolean value is null or empty", null)
                }
            }
            "getKeyValue", "get-key-value" -> {
                val key = call.argument<String>("key")
                if (!key.isNullOrEmpty()) {
                    val sharedPref = activity.getSharedPreferences("zylix", Context.MODE_PRIVATE)
                    result.success(sharedPref.getBoolean(key, false))
                } else {
                    result.error("INVALID_ARGUMENT", "Key is null or empty", null)
                }
            }
            "saveKeyValueInt", "save-key-value-int" -> {
                val key = call.argument<String>("key")
                val value = call.argument<Number>("value")?.toInt()
                if (!key.isNullOrEmpty() && value != null) {
                    val sharedPref = activity.getSharedPreferences("zylix", Context.MODE_PRIVATE)
                    sharedPref.edit().putInt(key, value).apply()
                    result.success(null)
                } else {
                    result.error("INVALID_ARGUMENT", "Key or int value is null or empty", null)
                }
            }
            "getKeyValueInt", "get-key-value-int" -> {
                val key = call.argument<String>("key")
                if (!key.isNullOrEmpty()) {
                    val sharedPref = activity.getSharedPreferences("zylix", Context.MODE_PRIVATE)
                    result.success(sharedPref.getInt(key, 0))
                } else {
                    result.error("INVALID_ARGUMENT", "Key is null or empty", null)
                }
            }
            "showNotification" -> {
                try {
                    val title = call.argument<String>("title") ?: "Zylix"
                    val message = call.argument<String>("message") ?: ""
                    val channelId = call.argument<String>("channelId") ?: "default_channel_id"
                    val success = NotificationHelper.showNotification(activity, title, message, channelId)
                    if (success) {
                        result.success(null)
                    } else {
                        result.error(
                            "NOTIFICATION_ERROR",
                            "No se pudo mostrar la notificación (posible falta de permiso)",
                            null
                        )
                    }
                } catch (e: Exception) {
                    Log.e(tag, "Error showing notification", e)
                    result.error("NOTIFICATION_ERROR", e.message ?: "Unknown error", null)
                }
            }
            "setExecutable" -> {
                val filePath = call.argument<String>("path")
                result.success(FileUtils.setExecutable(filePath))
            }
            "clearCache" -> {
                CoroutineScope(Dispatchers.IO).launch {
                    clearAppCache()
                    withContext(Dispatchers.Main) {
                        result.success(null)
                    }
                }
            }
            else -> return false
        }
        return true
    }

    private fun installApk(filePath: String) {
        val apkFile = File(filePath)
        if (!apkFile.exists()) return

        val intent = Intent(Intent.ACTION_VIEW)
        val apkUri: Uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            FileProvider.getUriForFile(activity, "${activity.packageName}.fileprovider", apkFile)
                .also { intent.flags = Intent.FLAG_GRANT_READ_URI_PERMISSION }
        } else {
            Uri.fromFile(apkFile)
        }

        intent.setDataAndType(apkUri, "application/vnd.android.package-archive")
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        activity.startActivity(intent)
    }

    fun clearAppCache() {
        try {
            activity.cacheDir?.takeIf { it.isDirectory }?.let { deleteDir(it) }
            activity.externalCacheDir?.takeIf { it.isDirectory }?.let { deleteDir(it) }
        } catch (e: Exception) {
            Log.e(tag, "Error clearing cache", e)
        }
    }

    private fun deleteDir(dir: File?): Boolean {
        if (dir != null && dir.isDirectory) {
            dir.list()?.forEach { child ->
                if (!deleteDir(File(dir, child))) return false
            }
        }
        return dir?.delete() ?: false
    }
}
