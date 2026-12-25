package com.yangzhiyu.daily_hub

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "daily_hub/open_file"
    private var methodChannel: MethodChannel? = null
    private var pendingFile: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractFromIntent(intent)?.let { pendingFile = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel?.setMethodCallHandler { call, result ->
            if (call.method == "consumeInitialFile") {
                result.success(pendingFile)
                pendingFile = null
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val fileMap = extractFromIntent(intent) ?: return
        if (methodChannel != null) {
            methodChannel?.invokeMethod("onFileOpened", fileMap)
        } else {
            pendingFile = fileMap
        }
    }

    private fun extractFromIntent(intent: Intent?): Map<String, String>? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val uri: Uri = intent.data ?: return null
        val displayName = queryDisplayName(uri) ?: uri.lastPathSegment ?: "document"
        val lower = displayName.lowercase()
        val mime = intent.type?.lowercase() ?: contentResolver.getType(uri)?.lowercase() ?: ""
        val extension = when {
            lower.endsWith(".pdf") || mime == "application/pdf" -> ".pdf"
            lower.endsWith(".md") || lower.endsWith(".markdown") || mime.contains("markdown") -> ".md"
            else -> return null
        }
        val finalName = if (lower.endsWith(".pdf") || lower.endsWith(".md") || lower.endsWith(".markdown")) {
            displayName
        } else {
            "$displayName$extension"
        }

        return try {
            val dir = File(cacheDir, "opened_docs").apply { mkdirs() }
            val safeName = "${System.currentTimeMillis()}_${finalName.replace(Regex("[^a-zA-Z0-9._\\-\\u4e00-\\u9fa5]"), "_")}"
            val outFile = File(dir, safeName)
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null
            mapOf("path" to outFile.absolutePath, "name" to finalName)
        } catch (_: Exception) {
            null
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
        } catch (_: Exception) {
            null
        }
    }
}
