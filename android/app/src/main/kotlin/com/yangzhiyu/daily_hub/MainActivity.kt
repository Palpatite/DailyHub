package com.yangzhiyu.daily_hub

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "daily_hub/open_file"
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var methodChannel: MethodChannel? = null
    private var dartReady = false
    private var pendingFile: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        cleanOldOpenedDocs()
        if (savedInstanceState == null) {
            handleViewIntentAsync(intent)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel?.setMethodCallHandler { call, result ->
            if (call.method == "consumeInitialFile") {
                dartReady = true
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
        handleViewIntentAsync(intent)
    }

    override fun onDestroy() {
        ioExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun cleanOldOpenedDocs() {
        ioExecutor.execute {
            try {
                val dir = File(cacheDir, "opened_docs")
                if (!dir.exists()) return@execute
                val cutoff = System.currentTimeMillis() - 24L * 60L * 60L * 1000L
                dir.listFiles()?.forEach { file ->
                    if (file.lastModified() < cutoff) file.delete()
                }
            } catch (_: Exception) {}
        }
    }

    private fun handleViewIntentAsync(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        val explicitMime = intent.type
        ioExecutor.execute {
            val fileMap = copyUriToCache(uri, explicitMime) ?: return@execute
            mainHandler.post {
                if (dartReady && methodChannel != null) {
                    methodChannel?.invokeMethod("onFileOpened", fileMap)
                } else {
                    pendingFile = fileMap
                }
            }
        }
    }

    private fun copyUriToCache(uri: Uri, explicitMime: String?): Map<String, String>? {
        var outFile: File? = null
        return try {
            val displayName = queryDisplayName(uri) ?: uri.lastPathSegment ?: "document"
            val lower = displayName.lowercase()
            val mime = (explicitMime ?: contentResolver.getType(uri) ?: "").lowercase()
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

            val dir = File(cacheDir, "opened_docs").apply { mkdirs() }
            outFile = File(dir, "doc_${System.currentTimeMillis()}$extension")
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null
            mapOf("path" to outFile.absolutePath, "name" to finalName)
        } catch (_: Exception) {
            outFile?.delete()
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
