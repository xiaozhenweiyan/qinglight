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
import java.util.concurrent.Callable
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong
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
                // 先探测总大小（Range 0-0），拿不到就退化为单连接下载
                var total = -1L
                try {
                    val probe = URL(url).openConnection() as HttpURLConnection
                    probe.connectTimeout = 8000
                    probe.readTimeout = 8000
                    probe.instanceFollowRedirects = true
                    probe.setRequestProperty("Range", "bytes=0-0")
                    val code = probe.responseCode
                    if (code == HttpURLConnection.HTTP_PARTIAL || code == HttpURLConnection.HTTP_OK) {
                        val cr = probe.getHeaderField("Content-Range")
                        val fromRange = cr?.substringAfterLast("/")?.toLongOrNull()
                        total = if (fromRange != null && fromRange > 0) fromRange else probe.contentLengthLong
                    }
                    probe.disconnect()
                } catch (_: Exception) {}

                // 多连接并行分块下载：单连接速度受限于运营商/代理的限速，
                // 4 路并行能显著提速；每块失败自动重试，支持断点续传。
                val workers = if (total >= 4 * 1024 * 1024) 4 else 1
                val partSize = if (total > 0) ((total + workers - 1) / workers) else 0L
                val progress = AtomicLong(0)
                val pool = Executors.newFixedThreadPool(workers)
                val tasks = ArrayList<Callable<Unit>>()
                for (i in 0 until workers) {
                    val from = i * partSize
                    val to = if (total > 0) min(from + partSize - 1, total - 1) else -1L
                    tasks.add(Callable {
                        raf_write_part(url, out, from, to, progress, total, events)
                    })
                }
                try {
                    val futures = pool.invokeAll(tasks)
                    for (f in futures) f.get()
                } finally {
                    pool.shutdownNow()
                }
                val length = out.length()
                if (length <= 0) throw IllegalStateException("下载内容为空")
                if (total > 0 && length != total) throw IllegalStateException("文件不完整（$length/$total）")
                Handler(Looper.getMainLooper()).post { result.success(out.absolutePath) }
            } catch (e: Exception) {
                val msg = e.cause?.message ?: e.message ?: "下载失败"
                Handler(Looper.getMainLooper()).post {
                    result.error("DOWNLOAD", msg, null)
                }
            }
        }
    }

    /// 下载单个分片到指定文件偏移，失败自动重试 3 次。
    private fun raf_write_part(
        url: String,
        out: File,
        from: Long,
        to: Long,
        progress: AtomicLong,
        total: Long,
        events: MethodChannel
    ) {
        var offset = from
        var lastError = "下载失败"
        var attempt = 0
        while (attempt < 4) {
            attempt++
            try {
                val conn = URL(url).openConnection() as HttpURLConnection
                conn.connectTimeout = 8000
                conn.readTimeout = 20000
                conn.instanceFollowRedirects = true
                conn.requestMethod = "GET"
                if (to >= from) conn.setRequestProperty("Range", "bytes=$offset-$to")
                val code = conn.responseCode
                if (code != HttpURLConnection.HTTP_OK && code != HttpURLConnection.HTTP_PARTIAL) {
                    lastError = "服务器返回 $code"
                    conn.disconnect()
                    continue
                }
                conn.inputStream.use { input ->
                    java.io.RandomAccessFile(out, "rw").use { raf ->
                        raf.seek(offset)
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            val n = input.read(buf)
                            if (n < 0) break
                            raf.write(buf, 0, n)
                            offset += n
                            progress.addAndGet(n.toLong())
                            if (total > 0) {
                                val p = (progress.get().toDouble() / total).coerceIn(0.0, 1.0)
                                Handler(Looper.getMainLooper()).post {
                                    events.invokeMethod("progress", mapOf("progress" to p), null)
                                }
                            }
                            if (to >= from && offset > to) break
                        }
                    }
                }
                conn.disconnect()
                if (to >= from && offset <= to) {
                    lastError = "分片未下完（$offset/$to）"
                    continue
                }
                return
            } catch (e: Exception) {
                lastError = e.message ?: "连接异常"
                try { Thread.sleep(400L * attempt) } catch (_: InterruptedException) {}
            }
        }
        throw IllegalStateException(lastError)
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
