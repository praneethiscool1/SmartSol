package com.smartsol.smartsol_mobile

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.smartsol.smartsol_mobile/share"
    private val REQUEST_CODE_SAVE_DOCUMENT = 2001

    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveFile: File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getExportDirectory" -> {
                    try {
                        val exportDir = File(applicationContext.cacheDir, "exports")
                        if (!exportDir.exists()) {
                            exportDir.mkdirs()
                        }
                        result.success(exportDir.absolutePath)
                    } catch (e: Exception) {
                        result.error("DIR_ERROR", e.localizedMessage ?: "Failed to get export directory", null)
                    }
                }
                "shareFile" -> {
                    val filePath = call.argument<String>("filePath")
                    val mimeType = call.argument<String>("mimeType") ?: "*/*"
                    val title = call.argument<String>("title") ?: "Share Session Export"
                    if (filePath != null) {
                        try {
                            val file = File(filePath)
                            if (!file.exists()) {
                                result.error("FILE_NOT_FOUND", "Export file does not exist at $filePath", null)
                                return@setMethodCallHandler
                            }
                            val uri = FileProvider.getUriForFile(
                                this,
                                "${applicationContext.packageName}.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = mimeType
                                putExtra(Intent.EXTRA_STREAM, uri)
                                clipData = ClipData.newRawUri("", uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(intent, title))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_ERROR", e.localizedMessage ?: "Share sheet failed", null)
                        }
                    } else {
                        result.error("INVALID_PATH", "File path cannot be null", null)
                    }
                }
                "saveFileToDevice" -> {
                    val filePath = call.argument<String>("filePath")
                    val suggestedName = call.argument<String>("suggestedName") ?: "SmartSol_Export"
                    val mimeType = call.argument<String>("mimeType") ?: "*/*"
                    if (filePath == null) {
                        result.error("INVALID_PATH", "File path cannot be null", null)
                        return@setMethodCallHandler
                    }
                    val file = File(filePath)
                    if (!file.exists()) {
                        result.error("FILE_NOT_FOUND", "Export file does not exist at $filePath", null)
                        return@setMethodCallHandler
                    }
                    if (pendingSaveResult != null) {
                        result.error("ALREADY_ACTIVE", "Another save operation is currently in progress", null)
                        return@setMethodCallHandler
                    }
                    try {
                        pendingSaveFile = file
                        pendingSaveResult = result
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = mimeType
                            putExtra(Intent.EXTRA_TITLE, suggestedName)
                        }
                        startActivityForResult(intent, REQUEST_CODE_SAVE_DOCUMENT)
                    } catch (e: Exception) {
                        pendingSaveFile = null
                        pendingSaveResult = null
                        result.error("SAVE_INIT_ERROR", e.localizedMessage ?: "Failed to open save picker", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_CODE_SAVE_DOCUMENT) {
            val callback = pendingSaveResult
            val srcFile = pendingSaveFile
            pendingSaveResult = null
            pendingSaveFile = null

            if (callback == null) return

            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val destUri: Uri = data.data!!
                try {
                    if (srcFile != null && srcFile.exists()) {
                        contentResolver.openOutputStream(destUri)?.use { outStream ->
                            srcFile.inputStream().use { inStream ->
                                inStream.copyTo(outStream)
                            }
                            outStream.flush()
                        }
                        callback.success(mapOf("status" to "saved", "uri" to destUri.toString()))
                    } else {
                        callback.error("FILE_ERROR", "Export file was removed before saving", null)
                    }
                } catch (e: Exception) {
                    callback.error("WRITE_ERROR", e.localizedMessage ?: "Failed to write document", null)
                }
            } else {
                callback.success(mapOf("status" to "cancelled"))
            }
        }
    }
}
