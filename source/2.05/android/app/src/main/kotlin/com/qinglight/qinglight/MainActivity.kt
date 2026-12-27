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
    private var pendingNotesResult: MethodChannel.Result? = null
    private var pendingExportContent = ""
    private var notesAction = ""

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 10086) {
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
            return
        }
        if (requestCode in 10087..10091) {
            val result = pendingNotesResult ?: return
            pendingNotesResult = null
            if (resultCode != Activity.RESULT_OK || data == null) {
                result.success(null)
                return
            }
            val action = notesAction
            notesAction = ""
            thread(start = true) {
                try {
                    val payload = when (action) {
                        "pickImage" -> handlePickImage(data, 1600)
                        "pickCover" -> handlePickImage(data, 480)
                        "pickFiles" -> handlePickFiles(data)
                        "readText" -> handleReadText(data)
                        "exportText" -> handleExportText(data)
                        else -> null
                    }
                    Handler(Looper.getMainLooper()).post { result.success(payload) }
                } catch (e: Exception) {
                    Handler(Looper.getMainLooper()).post {
                        result.error("NOTES_MEDIA", e.message, null)
                    }
                }
            }
        }
    }

    private fun displayName(uri: android.net.Uri): String {
        val name: String?
        val cursor = contentResolver.query(uri, null, null, null, null)
        name = cursor?.use {
            val idx = it.getColumnIndex(android.provider.MediaStore.MediaColumns.DISPLAY_NAME)
            if (idx >= 0 && it.moveToFirst()) it.getString(idx) else null
        }
        return name ?: uri.lastPathSegment ?: "file"
    }

    private fun handlePickImage(data: Intent, maxSide: Int): Map<String, Any> {
        val uri = data.data ?: throw IllegalStateException("未选择图片")
        contentResolver.openInputStream(uri)!!.use { input ->
            val src = BitmapFactory.decodeStream(input)
                ?: throw IllegalStateException("无法读取图片")
            val scale = min(min(maxSide.toFloat() / src.width, maxSide.toFloat() / src.height), 1f)
            val w = maxOf(1, (src.width * scale).toInt())
            val h = maxOf(1, (src.height * scale).toInt())
            val small = if (scale < 1f) Bitmap.createScaledBitmap(src, w, h, true) else src
            val dir = File(filesDir, "notes_media").apply { mkdirs() }
            val out = File(dir, "img_${System.currentTimeMillis()}.jpg")
            FileOutputStream(out).use { fos ->
                small.compress(Bitmap.CompressFormat.JPEG, 88, fos)
                fos.flush()
            }
            return mapOf(
                "path" to out.absolutePath,
                "name" to displayName(uri),
                "width" to w,
                "height" to h,
                "size" to out.length()
            )
        }
    }

    private fun handlePickFiles(data: Intent): List<Map<String, Any>> {
        val uris = mutableListOf<android.net.Uri>()
        if (data.clipData != null) {
            val clip = data.clipData ?: error("")
            for (i in 0 until clip.itemCount) uris.add(clip.getItemAt(i).uri)
        } else if (data.data != null) {
            uris.add(data.data!!)
        }
        val dir = File(filesDir, "notes_attachments").apply { mkdirs() }
        val out = mutableListOf<Map<String, Any>>()
        for (uri in uris) {
            val rawName = displayName(uri).replace(Regex("[/\\\\]"), "_")
            val safe = rawName.ifEmpty { "attachment" }
            val file = File(dir, "${System.currentTimeMillis()}_${safe}")
            contentResolver.openInputStream(uri)!!.use { input ->
                FileOutputStream(file).use { fos -> input.copyTo(fos) }
            }
            out.add(mapOf("path" to file.absolutePath, "name" to safe, "size" to file.length()))
        }
        return out
    }

    private fun handleReadText(data: Intent): Map<String, Any> {
        val uri = data.data ?: throw IllegalStateException("未选择文件")
        val text = contentResolver.openInputStream(uri)!!.use { it.bufferedReader().readText() }
        return mapOf("name" to displayName(uri), "text" to text)
    }

    private fun handleExportText(data: Intent): Boolean {
        val uri = data.data ?: throw IllegalStateException("未指定导出位置")
        val content = pendingExportContent
        pendingExportContent = ""
        contentResolver.openOutputStream(uri)!!.use { it.write(content.toByteArray(Charsets.UTF_8)) }
        return true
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

        MethodChannel(messenger, "com.qinglight.qinglight/notesMedia")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickImage", "pickCover" -> {
                        pendingNotesResult = result
                        notesAction = call.method
                        val pick = Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI)
                            .apply { type = "image/*" }
                        try {
                            startActivityForResult(pick, if (call.method == "pickCover") 10088 else 10087)
                        } catch (e: Exception) {
                            pendingNotesResult = null
                            result.error("NOTES_MEDIA", e.message, null)
                        }
                    }
                    "pickFiles" -> {
                        pendingNotesResult = result
                        notesAction = "pickFiles"
                        val pick = Intent(Intent.ACTION_GET_CONTENT)
                            .apply {
                                type = "*/*"
                                addCategory(Intent.CATEGORY_OPENABLE)
                                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                            }
                        try {
                            startActivityForResult(Intent.createChooser(pick, "选择附件"), 10089)
                        } catch (e: Exception) {
                            pendingNotesResult = null
                            result.error("NOTES_MEDIA", e.message, null)
                        }
                    }
                    "readText" -> {
                        pendingNotesResult = result
                        notesAction = "readText"
                        val pick = Intent(Intent.ACTION_GET_CONTENT)
                            .apply {
                                type = "*/*"
                                addCategory(Intent.CATEGORY_OPENABLE)
                            }
                        try {
                            startActivityForResult(Intent.createChooser(pick, "选择 Markdown 或 JSON 文件"), 10090)
                        } catch (e: Exception) {
                            pendingNotesResult = null
                            result.error("NOTES_MEDIA", e.message, null)
                        }
                    }
                    "exportText" -> {
                        pendingNotesResult = result
                        notesAction = "exportText"
                        pendingExportContent = call.argument<String>("content") ?: ""
                        val name = call.argument<String>("name") ?: "qinglight-notes.md"
                        val create = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .apply {
                                type = "text/plain"
                                addCategory(Intent.CATEGORY_OPENABLE)
                                putExtra(Intent.EXTRA_TITLE, name)
                            }
                        try {
                            startActivityForResult(create, 10091)
                        } catch (e: Exception) {
                            pendingNotesResult = null
                            result.error("NOTES_MEDIA", e.message, null)
                        }
                    }
                    "openFile" -> {
                        val path = call.argument<String>("path") ?: ""
                        val file = File(path)
                        if (!file.exists()) {
                            result.success(false)
                        } else {
                            try {
                                val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                                val mime = contentResolver.getType(uri) ?: "application/octet-stream"
                                startActivity(Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(uri, mime)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                })
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("NOTES_MEDIA", e.message, null)
                            }
                        }
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        if (!url.startsWith("http://") && !url.startsWith("https://")) {
                            result.success(false)
                        } else {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)))
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("NOTES_MEDIA", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        val updateEvents = MethodChannel(messenger, "com.qinglight.qinglight/updateEvents")
        MethodChannel(messenger, "com.qinglight.qinglight/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "downloadApk" -> {
                        val urls = call.argument<List<String>>("urls")
                            ?.filter { it.isNotBlank() }
                            ?: listOfNotNull(call.argument<String>("url")).filter { it.isNotBlank() }
                        val name = call.argument<String>("fileName") ?: "update.apk"
                        downloadApk(urls, name, updateEvents, result)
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

    /// 单源测速：只读取前 128KB，返回字节/秒；失败返回 -1。
    private fun probeSpeed(url: String, bytes: Int = 131072, timeoutMs: Int = 3500): Long {
        val start = System.currentTimeMillis()
        try {
            val conn = URL(url).openConnection() as HttpURLConnection
            conn.connectTimeout = timeoutMs
            conn.readTimeout = timeoutMs
            conn.instanceFollowRedirects = true
            conn.requestMethod = "GET"
            conn.setRequestProperty("Range", "bytes=0-${bytes - 1}")
            val code = conn.responseCode
            if (code != HttpURLConnection.HTTP_OK && code != HttpURLConnection.HTTP_PARTIAL) {
                conn.disconnect()
                return -1L
            }
            var read = 0L
            conn.inputStream.use { input ->
                val buf = ByteArray(16 * 1024)
                while (read < bytes) {
                    val n = input.read(buf)
                    if (n < 0) break
                    read += n
                }
            }
            conn.disconnect()
            if (read <= 0) return -1L
            val ms = (System.currentTimeMillis() - start).coerceAtLeast(1L)
            return read * 1000L / ms
        } catch (_: Exception) {
            return -1L
        }
    }

    /// 并行测速所有候选源，按速度从快到慢排序；全部失败时按原顺序返回。
    private fun rankSources(urls: List<String>): List<String> {
        val speeds = java.util.concurrent.ConcurrentHashMap<String, Long>()
        val workers = urls.map { u ->
            Thread {
                val s = probeSpeed(u)
                if (s > 0) speeds[u] = s
            }.also { it.start() }
        }
        for (w in workers) {
            try { w.join(5000) } catch (_: InterruptedException) {}
        }
        val ranked = speeds.entries.sortedByDescending { it.value }.map { it.key }
        return if (ranked.isEmpty()) urls else ranked
    }

    private fun downloadApk(
        urls: List<String>,
        fileName: String,
        events: MethodChannel,
        result: MethodChannel.Result
    ) {
        thread(start = true) {
            try {
                val dir = File(filesDir, "updates").apply { mkdirs() }
                val safe = fileName.substringAfterLast('/').ifEmpty { "update.apk" }
                val out = File(dir, safe)
                // 下载前并行测速所有候选源（Pages / Release / 镜像），选最快的下载；
                // 单源失败自动换下一个。已下载的部分文件保留在 updates/ 下，
                // 退出软件后再次下载会从断点续传，不会从头重来。
                val ranked = rankSources(urls)
                var lastError = "下载失败"
                var ok = false
                for (url in ranked) {
                    if (ok) break
                    var attempt = 0
                    while (attempt < 2 && !ok) {
                        attempt++
                        try {
                            var offset = if (out.exists()) out.length() else 0L
                            val conn = URL(url).openConnection() as HttpURLConnection
                            conn.connectTimeout = 8000
                            conn.readTimeout = 25000
                            conn.instanceFollowRedirects = true
                            conn.requestMethod = "GET"
                            if (offset > 0) conn.setRequestProperty("Range", "bytes=$offset-")
                            val code = conn.responseCode
                            if (code == 416) {
                                // 本地文件已达到服务器上的完整大小，直接视为下载完成
                                conn.disconnect()
                                if (out.exists() && out.length() > 0) {
                                    ok = true
                                } else {
                                    lastError = "下载内容为空"
                                }
                                break
                            }
                            if (code != HttpURLConnection.HTTP_OK && code != HttpURLConnection.HTTP_PARTIAL) {
                                lastError = "服务器返回 $code"
                                conn.disconnect()
                                break // 换下一个源
                            }
                            if (code == HttpURLConnection.HTTP_OK) offset = 0L // 不支持续传则重头来
                            val cr = conn.getHeaderField("Content-Range")
                            val fromRange = cr?.substringAfterLast("/")?.toLongOrNull()
                            val len = conn.contentLengthLong
                            val total = when {
                                fromRange != null && fromRange > 0 -> fromRange
                                len > 0 -> len + offset
                                else -> -1L
                            }
                            val append = offset > 0 && code == HttpURLConnection.HTTP_PARTIAL
                            var pos = offset
                            conn.inputStream.use { input ->
                                FileOutputStream(out, append).use { output ->
                                    val buf = ByteArray(64 * 1024)
                                    var lastReport = pos
                                    while (true) {
                                        val n = input.read(buf)
                                        if (n < 0) break
                                        output.write(buf, 0, n)
                                        pos += n
                                        if (total > 0 && pos - lastReport > total / 100) {
                                            lastReport = pos
                                            val p = (pos.toDouble() / total).coerceIn(0.0, 1.0)
                                            Handler(Looper.getMainLooper()).post {
                                                events.invokeMethod("progress", mapOf("progress" to p), null)
                                            }
                                        }
                                    }
                                }
                            }
                            conn.disconnect()
                            val size = if (out.exists()) out.length() else 0L
                            if (total > 0 && size < total) {
                                lastError = "下载不完整（$size/$total）"
                                continue
                            }
                            ok = true
                        } catch (e: Exception) {
                            lastError = e.message ?: "连接异常"
                            try { Thread.sleep(400L * attempt) } catch (_: InterruptedException) {}
                        }
                    }
                }
                if (!ok) throw IllegalStateException(lastError)
                val length = out.length()
                if (length <= 0) throw IllegalStateException("下载内容为空")
                Handler(Looper.getMainLooper()).post { result.success(out.absolutePath) }
            } catch (e: Exception) {
                Handler(Looper.getMainLooper()).post {
                    result.error("DOWNLOAD", e.message ?: "下载失败", null)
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
