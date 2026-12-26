package com.streak.app

import android.app.Activity
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.Uri
import android.provider.OpenableColumns
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.nio.charset.StandardCharsets
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {

    private val channelName = "streak/app_icon"
    private val safChannelName = "streak/saf_file"
    private var channel: MethodChannel? = null
    private var safChannel: MethodChannel? = null
    private var pendingSafResult: MethodChannel.Result? = null
    private val safExecutor = Executors.newSingleThreadExecutor()
    private val applyInsetsRunnable = Runnable { window?.decorView?.requestApplyInsets() }
    private var focusChannel: MethodChannel? = null
    private var wasNight: Boolean? = null

    private val aliases = mapOf(
        "default" to ".MainActivityDefault",
        "neutral" to ".MainActivityNeutral",
        "accent" to ".MainActivityAccent",
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NotificationStore.repairFor(applicationContext, buildVersion())
        WidgetRefreshReceiver.schedule(applicationContext)
        wasNight = WidgetConfig.isNight(applicationContext)
        focusChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FocusBridge.CHANNEL)
                .also { FocusBridge.attach(applicationContext, it) }
        HealthBridge.attach(this, MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HealthBridge.CHANNEL))
        SoundBridge.attach(applicationContext, MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SoundBridge.CHANNEL))
        live = this
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "setIcon" -> {
                        setIcon(call.argument<String>("icon") ?: "default")
                        result.success(true)
                    }
                    "setSecure" -> {
                        setSecure(call.argument<Boolean>("secure") ?: false)
                        result.success(true)
                    }
                    "dismissNotifications" -> {
                        val manager =
                            getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                        call.argument<List<Int>>("ids")?.forEach { manager.cancel(it) }
                        result.success(true)
                    }
                    "consumeLaunchHabit" -> result.success(takeHabitId(intent))
                    "consumeLaunchFocus" -> result.success(takeFocusId(intent))
                    "consumeLaunchPage" -> result.success(takePage(intent))
                    "openWidgetEditor" -> {
                        startActivity(
                            Intent(this@MainActivity, WidgetConfigActivity::class.java)
                                .putExtra(WidgetConfigActivity.EXTRA_TEMPLATE, call.argument<String>("kind")),
                        )
                        result.success(true)
                    }
                    "widgetPreview" -> result.success(widgetPreview(call.argument<String>("kind")))
                    "systemAccent" -> result.success(
                        if (android.os.Build.VERSION.SDK_INT >= 31)
                            resources.getColor(android.R.color.system_accent1_500, theme)
                        else null,
                    )
                    else -> result.notImplemented()
                }
            }
        }
        safChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, safChannelName).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickMarkdownFile" -> {
                        pendingSafResult?.success(null)
                        pendingSafResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("text/markdown", "text/plain", "application/octet-stream"))
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                            )
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_PICK_MD)
                        } catch (e: ActivityNotFoundException) {
                            pendingSafResult = null
                            result.error("NO_PICKER", e.message, null)
                        }
                    }
                    "createMarkdownFile" -> {
                        pendingSafResult?.success(null)
                        pendingSafResult = result
                        val suggested = call.argument<String>("name") ?: "dailyhub_todos.md"
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "text/markdown"
                            putExtra(Intent.EXTRA_TITLE, suggested)
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                            )
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_CREATE_MD)
                        } catch (e: ActivityNotFoundException) {
                            pendingSafResult = null
                            result.error("NO_PICKER", e.message, null)
                        }
                    }
                    "readText" -> {
                        val uriStr = call.argument<String>("uri")
                        if (uriStr.isNullOrEmpty()) {
                            result.error("INVALID_URI", "URI is empty", null)
                            return@setMethodCallHandler
                        }
                        safExecutor.execute {
                            try {
                                val stream = contentResolver.openInputStream(Uri.parse(uriStr))
                                    ?: throw IllegalStateException("Unable to open input stream")
                                val text = stream.use {
                                    it.readBytes().toString(StandardCharsets.UTF_8)
                                }
                                runOnUiThread { result.success(text) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("READ_FAILED", e.message, null) }
                            }
                        }
                    }
                    "writeText" -> {
                        val uriStr = call.argument<String>("uri")
                        val content = call.argument<String>("content") ?: ""
                        if (uriStr.isNullOrEmpty()) {
                            result.error("INVALID_URI", "URI is empty", null)
                            return@setMethodCallHandler
                        }
                        safExecutor.execute {
                            try {
                                val uri = Uri.parse(uriStr)
                                val bytes = content.toByteArray(StandardCharsets.UTF_8)
                                val stream = try {
                                    contentResolver.openOutputStream(uri, "rwt")
                                } catch (_: Exception) {
                                    null
                                } ?: try {
                                    contentResolver.openOutputStream(uri, "wt")
                                } catch (_: Exception) {
                                    null
                                } ?: contentResolver.openOutputStream(uri, "w")
                                    ?: throw IllegalStateException("Unable to open output stream")
                                stream.use {
                                    it.write(bytes)
                                    it.flush()
                                }
                                runOnUiThread { result.success(true) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("WRITE_FAILED", e.message, null) }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_PICK_MD || requestCode == REQ_CREATE_MD) {
            val callback = pendingSafResult
            pendingSafResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback?.success(null)
                return
            }
            val uri = data.data!!
            val grantedFlags = data.flags and (
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
            var writePersisted = false
            if (grantedFlags != 0) {
                try {
                    contentResolver.takePersistableUriPermission(uri, grantedFlags)
                    writePersisted = (grantedFlags and Intent.FLAG_GRANT_WRITE_URI_PERMISSION) != 0
                } catch (_: SecurityException) {
                    // Fallback: attempt read-only persistence if write wasn't persistable.
                    if ((grantedFlags and Intent.FLAG_GRANT_READ_URI_PERMISSION) != 0) {
                        try {
                            contentResolver.takePersistableUriPermission(
                                uri,
                                Intent.FLAG_GRANT_READ_URI_PERMISSION,
                            )
                        } catch (_: SecurityException) {
                        }
                    }
                }
            }
            callback?.success(
                mapOf(
                    "uri" to uri.toString(),
                    "name" to queryDisplayName(uri),
                    "writePersisted" to writePersisted,
                ),
            )
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun queryDisplayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) {
                    val name = cursor.getString(idx)
                    if (!name.isNullOrEmpty()) return name
                }
            }
        }
        return uri.lastPathSegment ?: "todo.md"
    }

    override fun onResume() {
        super.onResume()
        refreshWindowInsets()
    }

    override fun onPause() {
        window?.decorView?.removeCallbacks(applyInsetsRunnable)
        super.onPause()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            refreshWindowInsets()
        }
    }

    private fun refreshWindowInsets() {
        val decor = window?.decorView ?: return
        decor.removeCallbacks(applyInsetsRunnable)
        decor.post(applyInsetsRunnable)
        decor.postDelayed(applyInsetsRunnable, 120L)
    }

    override fun onDestroy() {
        window?.decorView?.removeCallbacks(applyInsetsRunnable)
        if (live === this) live = null
        pendingSafResult?.success(null)
        pendingSafResult = null
        safChannel?.setMethodCallHandler(null)
        safExecutor.shutdownNow()
        FocusBridge.detach(focusChannel)
        SoundBridge.detach()
        super.onDestroy()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        val night = (newConfig.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES
        if (night == wasNight) return
        wasNight = night
        WidgetRefreshReceiver.refreshAll(applicationContext)
    }

    private fun setSecure(secure: Boolean) = runOnUiThread {
        if (secure) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun buildVersion(): Long = try {
        val info = packageManager.getPackageInfo(packageName, 0)
        info.longVersionCode * 1000 + (info.lastUpdateTime % 1000)
    } catch (e: Exception) {
        0L
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        takeHabitId(intent)?.let { channel?.invokeMethod("openHabit", it) }
        takeFocusId(intent)?.let { channel?.invokeMethod("startFocus", it) }
        takePage(intent)?.let { channel?.invokeMethod("openPage", it) }
    }

    private fun takeHabitId(intent: Intent?): String? {
        val habitId = intent?.getStringExtra("openHabitId") ?: return null
        intent.removeExtra("openHabitId")
        return habitId
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (HealthBridge.onPermissionResult(requestCode, grantResults)) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun takePage(intent: Intent?): String? {
        if (HealthBridge.isUsageIntent(intent)) return "health"
        val page = intent?.getStringExtra(EXTRA_OPEN_PAGE) ?: return null
        intent.removeExtra(EXTRA_OPEN_PAGE)
        return page
    }

    private fun takeFocusId(intent: Intent?): String? {
        val key = WidgetActionReceiver.EXTRA_START_FOCUS
        val habitId = intent?.getStringExtra(key) ?: return null
        intent.removeExtra(key)
        return habitId
    }

    private fun widgetPreview(kind: String?): ByteArray? {
        val shot = when (kind) {
            "today" -> R.drawable.widget_preview_shot_today
            "stats" -> R.drawable.widget_preview_shot_stats
            "heatmap" -> R.drawable.widget_preview_shot_heatmap
            "todos" -> R.drawable.widget_preview_shot_todos
            "focus" -> R.drawable.widget_preview_shot_focus
            else -> R.drawable.widget_preview_shot_week
        }
        return resources.openRawResource(shot).use { it.readBytes() }
    }

    private fun setIcon(key: String) {
        val pm = packageManager
        val pkg = packageName
        aliases.forEach { (name, suffix) ->
            val enabled = name == key
            pm.setComponentEnabledSetting(
                ComponentName(pkg, "com.streak.app" + suffix),
                if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
    }

    companion object {
        private const val REQ_PICK_MD = 9411
        private const val REQ_CREATE_MD = 9412
        private var live: MainActivity? = null

        fun deliverLink(link: String, fallback: () -> Unit) {
            val target = live?.channel ?: return fallback()
            target.invokeMethod("link", link, object : MethodChannel.Result {
                override fun success(result: Any?) {}
                override fun error(code: String, message: String?, details: Any?) = fallback()
                override fun notImplemented() = fallback()
            })
        }
    }
}
