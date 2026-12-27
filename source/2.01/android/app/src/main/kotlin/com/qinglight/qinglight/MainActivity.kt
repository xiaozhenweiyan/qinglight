package com.qinglight.qinglight

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale
import kotlin.concurrent.thread
import kotlin.math.min

class MainActivity : FlutterActivity() {
    private var pendingAvatarResult: MethodChannel.Result? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 10086) return
        val result = pendingAvatarResult ?: return
        pendingAvatarResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }
        val uri = data.data ?: return
        thread(start = true) {
            try {
                contentResolver.openInputStream(uri)!!.use { input ->
                    val src = BitmapFactory.decodeStream(input)
                        ?: throw IllegalStateException("无法读取图片")
                    val maxSide = 320
                    val scale = min(min(maxSide.toFloat() / src.width, maxSide.toFloat() / src.height), 1f)
                    val w = maxOf(1, (src.width * scale).toInt())
                    val h = maxOf(1, (src.height * scale).toInt())
                    val small = Bitmap.createScaledBitmap(src, w, h, true)
                    val out = ByteArrayOutputStream()
                    small.compress(Bitmap.CompressFormat.PNG, 92, out)
                    Handler(Looper.getMainLooper()).post { result.success(out.toByteArray()) }
                }
            } catch (e: Exception) {
                Handler(Looper.getMainLooper()).post {
                    result.error("PICK_AVATAR", e.message, null)
                }
            }
        }
    }
    /// 固定应用语言为简体中文，使系统文本选择菜单也显示「剪切 / 复制 / 粘贴」。
    override fun attachBaseContext(base: Context?) {
        val ctx = base ?: return super.attachBaseContext(null)
        val locale = Locale("zh", "CN")
        Locale.setDefault(locale)
        val config = Configuration(ctx.resources.configuration)
        config.setLocale(locale)
        super.attachBaseContext(ctx.createConfigurationContext(config))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "com.qinglight.qinglight/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "filesDir") {
                    result.success(applicationContext.filesDir.absolutePath)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(messenger, "com.qinglight.qinglight/avatar")
            .setMethodCallHandler { call, result ->
                if (call.method == "pickImage") {
                    pendingAvatarResult = result
                    val pick = Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI)
                        .apply { type = "image/*" }
                    try {
                        startActivityForResult(pick, 10086)
                    } catch (e: Exception) {
                        pendingAvatarResult = null
                        result.error("PICK_AVATAR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        val updateEvents = MethodChannel(messenger, "com.qinglight.qinglight/updateEvents")
        MethodChannel(messenger, "com.qinglight.qinglight/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "downloadApk" -> {
                        val url = call.argument<String>("url") ?: ""
                        val name = call.argument<String>("fileName") ?: "update.apk"
                        downloadApk(url, name, updateEvents, result)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(installApk(path))
                    }
                    else -> result.notImplemented()
                }
            }
        // 冲浪浏览器由官方 webview_flutter 插件自动注册（GeneratedPluginRegistrant），
        // 不再手写 PlatformView，避免创建时序与混合渲染导致的空白 / 通道丢失。
    }

    private fun downloadApk(
        url: String,
        fileName: String,
        events: MethodChannel,
        result: MethodChannel.Result
    ) {
        thread(start = true) {
            try {
                val dir = File(filesDir, "updates").apply { mkdirs() }
                val safe = fileName.substringAfterLast('/').ifEmpty { "update.apk" }
                val out = File(dir, safe)
                val conn = URL(url).openConnection() as HttpURLConnection
                conn.connectTimeout = 15000
                conn.readTimeout = 20000
                conn.instanceFollowRedirects = true
                conn.requestMethod = "GET"
                if (conn.responseCode != HttpURLConnection.HTTP_OK) {
                    Handler(Looper.getMainLooper()).post {
                        result.error("HTTP", "HTTP ${conn.responseCode}", null)
                    }
                    conn.disconnect()
                    return@thread
                }
                val total = conn.contentLengthLong
                val buf = ByteArray(16 * 1024)
                var read = 0L
                conn.inputStream.use { input ->
                    FileOutputStream(out).use { output ->
                        while (true) {
                            val n = input.read(buf)
                            if (n < 0) break
                            output.write(buf, 0, n)
                            read += n
                            if (total > 0) {
                                val progress = (read.toDouble() / total).coerceIn(0.0, 1.0)
                                Handler(Looper.getMainLooper()).post {
                                    events.invokeMethod("progress", mapOf("progress" to progress), null)
                                }
                            }
                        }
                    }
                }
                conn.disconnect()
                Handler(Looper.getMainLooper()).post { result.success(out.absolutePath) }
            } catch (e: Exception) {
                Handler(Looper.getMainLooper()).post {
                    result.error("DOWNLOAD", e.message, null)
                }
            }
        }
    }

    private fun installApk(path: String): Boolean {
        val file = File(path)
        if (!file.exists()) return false
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
