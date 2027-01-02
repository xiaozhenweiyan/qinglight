package com.qinglight.qinglight

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.MediaStore
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.util.Collections
import java.util.Locale
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread
import kotlin.math.min

class MainActivity : FlutterActivity() {
    private var pendingAvatarResult: MethodChannel.Result? = null
    private var pendingNotesResult: MethodChannel.Result? = null
    private var pendingScanResult: MethodChannel.Result? = null
    private var pendingVisualResult: MethodChannel.Result? = null
    private var pendingExportContent = ""
    private var notesAction = ""

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 10089) {
            val result = pendingScanResult ?: return
            pendingScanResult = null
            val code = if (resultCode == Activity.RESULT_OK)
                data?.getStringExtra("SCAN_RESULT")
                    ?: data?.getStringExtra("com.google.zxing.client.android.SCAN_RESULT")
                    ?: data?.dataString
            else null
            result.success(code)
            return
        }
        if (requestCode == 10091) {
            val result = pendingVisualResult ?: return
            pendingVisualResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                result.success(null)
                return
            }
            try {
                result.success(handlePickImage(data, 1600))
            } catch (e: Exception) {
                result.error("PICK_VISUAL_IMAGE", e.message, null)
            }
            return
        }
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

    /// 将像素画或拼豆图纸以 PNG 存入相册「轻light」目录。
    private fun savePngToGallery(bytes: ByteArray, name: String): Boolean {
        return try {
            val safe = name.replace(Regex("[/\\\\]"), "_").ifEmpty { "轻light图片.png" }
            val fileName = if (safe.endsWith(".png", true)) safe else "$safe.png"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                    put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/轻light")
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                    ?: return false
                contentResolver.openOutputStream(uri)?.use { it.write(bytes) } ?: return false
                values.clear()
                values.put(MediaStore.Images.Media.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
                true
            } else {
                val dir = File(
                    Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
                    "轻light"
                ).apply { mkdirs() }
                val out = File(dir, "${System.currentTimeMillis()}_$fileName")
                FileOutputStream(out).use { it.write(bytes) }
                MediaScannerConnection.scanFile(this, arrayOf(out.absolutePath), arrayOf("image/png"), null)
                true
            }
        } catch (e: Exception) {
            false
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

        MethodChannel(messenger, "com.qinglight.qinglight/scanner")
            .setMethodCallHandler { call, result ->
                if (call.method == "openScanner") {
                    pendingScanResult = result
                    try {
                        val scan = Intent(this, QScannerActivity::class.java)
                            .apply {
                                putExtra(
                                    "SCAN_FORMATS",
                                    "QR_CODE,CODE_128,CODE_39,EAN_13,EAN_8,UPC_A,UPC_E,ITF,PDF_417,DATA_MATRIX"
                                )
                                putExtra("SCAN_PROMPT", "对准二维码或条码")
                            }
                        startActivityForResult(scan, 10089)
                    } catch (e: Exception) {
                        pendingScanResult = null
                        result.error("OPEN_SCANNER", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        // 2.31.12：像素 / 拼豆工具的相册选图与 PNG 保存
        MethodChannel(messenger, "com.qinglight.qinglight/visualTools")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickImage" -> {
                        pendingVisualResult = result
                        val pick = Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI)
                            .apply { type = "image/*" }
                        try {
                            startActivityForResult(pick, 10091)
                        } catch (e: Exception) {
                            pendingVisualResult = null
                            result.error("PICK_VISUAL_IMAGE", e.message, null)
                        }
                    }
                    "savePng" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val name = call.argument<String>("name") ?: "轻light图片.png"
                        result.success(if (bytes == null) false else savePngToGallery(bytes, name))
                    }
                    else -> result.notImplemented()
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
                    "probeSources" -> probeSources(call, result)
                    "downloadApk" -> {
                        val urls = call.argument<List<String>>("urls")
                            ?.filter { it.isNotBlank() }
                            ?: listOfNotNull(call.argument<String>("url")).filter { it.isNotBlank() }
                        val orderedUrls = call.argument<List<String>>("orderedUrls")
                            ?.filter { it.isNotBlank() } ?: urls
                        val orderedNames = call.argument<List<String>>("orderedNames")
                            ?: orderedUrls.map { "下载源" }
                        val name = call.argument<String>("fileName") ?: "update.apk"
                        downloadApk(orderedUrls, orderedNames, name, updateEvents, result)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(installApk(path))
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, "com.qinglight.qinglight/chrono")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepScreenOn" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        result.success(true)
                    }
                    "notifyRunning" -> {
                        val label = call.argument<String>("label") ?: "倒计时"
                        val clock = call.argument<String>("clock") ?: ""
                        val body = if (clock.isBlank()) "计时进行中 · 点击查看" else "剩余 $clock"
                        postChronoNotification("双向沙漏 · $label", body, ongoing = true, finish = false)
                        result.success(true)
                    }
                    "notifyFinish" -> {
                        val label = call.argument<String>("label") ?: "倒计时"
                        postChronoNotification("时间到 · $label", "点击回到双向沙漏", ongoing = false, finish = true)
                        vibrateFinish()
                        result.success(true)
                    }
                    "notifyStop" -> {
                        (getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager)
                            ?.cancel(7799)
                        result.success(true)
                    }
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 10092)
                            result.success(false)
                        } else {
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        // 冲浪浏览器由官方 webview_flutter 插件自动注册（GeneratedPluginRegistrant），
        // 不再手写 PlatformView，避免创建时序与混合渲染导致的空白 / 通道丢失。
    }

    private fun ensureChronoChannel(): String {
        val id = "qinglight_chrono"
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return id
            val ch = NotificationChannel(id, "双向沙漏提醒", NotificationManager.IMPORTANCE_DEFAULT)
            ch.description = "倒计时进行中与时间到提醒"
            ch.enableVibration(true)
            nm.createNotificationChannel(ch)
        }
        return id
    }

    private fun postChronoNotification(title: String, body: String, ongoing: Boolean, finish: Boolean) {
        try {
            val id = ensureChronoChannel()
            val intent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val flags = if (Build.VERSION.SDK_INT >= 23)
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            else PendingIntent.FLAG_UPDATE_CURRENT
            val pi = PendingIntent.getActivity(this, 7799, intent, flags)
            val builder = if (Build.VERSION.SDK_INT >= 26)
                Notification.Builder(this, id)
            else
                Notification.Builder(this)
            builder.setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentIntent(pi)
                .setOngoing(ongoing)
                .setAutoCancel(!ongoing)
            if (!ongoing && Build.VERSION.SDK_INT >= 23) {
                builder.setStyle(Notification.BigTextStyle().bigText(body))
            }
            if (finish) {
                builder.setPriority(Notification.PRIORITY_MAX)
                builder.setVibrate(longArrayOf(0, 320, 160, 320, 160, 480))
            }
            (getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager)
                ?.notify(7799, builder.build())
        } catch (_: Exception) {}
    }

    private fun vibrateFinish() {
        try {
            val vib = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
            val pattern = longArrayOf(0, 320, 160, 320, 160, 480)
            if (Build.VERSION.SDK_INT >= 26) {
                vib.vibrate(VibrationEffect.createWaveform(pattern, -1))
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(pattern, -1)
            }
        } catch (_: Exception) {}
    }

    private fun emit(events: MethodChannel, method: String, args: Map<String, Any>) {
        Handler(Looper.getMainLooper()).post { events.invokeMethod(method, args, null) }
    }

    /// 逐级探测候选源：Dart 侧先只传「已知最快源」，给足 5 秒、读前 256KB，
    /// 用首字节到达后的传输耗时算速度；通过就直接用它下载，不再打扰慢源。
    /// 只有最快源不可用时才会把其余备用源送来一起并行测速。
    private fun probeSources(call: MethodCall, result: MethodChannel.Result) {
        val urls = call.argument<List<String>>("urls") ?: emptyList()
        val names = call.argument<List<String>>("names") ?: emptyList()
        val minBps = (call.argument<Int>("minBps") ?: 0).toLong()
        thread(start = true) {
            val latch = CountDownLatch(urls.size.coerceAtLeast(1))
            val box = Collections.synchronizedList(mutableListOf<Map<String, Any>>())
            val done = AtomicBoolean(false)
            urls.forEachIndexed { index, u ->
                thread(start = true) {
                    val start = System.currentTimeMillis()
                    val deadline = start + 6000L
                    var ok = false
                    var bps = 0L
                    try {
                        val conn = URL(u).openConnection() as HttpURLConnection
                        conn.connectTimeout = 3500
                        conn.readTimeout = 3500
                        conn.instanceFollowRedirects = true
                        conn.requestMethod = "GET"
                        conn.setRequestProperty("Range", "bytes=0-524287")
                        conn.setRequestProperty("Accept-Encoding", "identity")
                        val code = conn.responseCode
                        if (code == HttpURLConnection.HTTP_OK || code == HttpURLConnection.HTTP_PARTIAL) {
                            val buf = ByteArray(16 * 1024)
                            var got = 0L
                            var readStart = 0L
                            conn.inputStream.use { input ->
                                while (got < 512 * 1024 && System.currentTimeMillis() < deadline) {
                                    val n = input.read(buf, 0, minOf(buf.size, (512 * 1024 - got).toInt()))
                                    if (n < 0) break
                                    if (readStart == 0L) readStart = System.currentTimeMillis()
                                    got += n
                                }
                            }
                            val ms = if (readStart > 0L)
                                (System.currentTimeMillis() - readStart).coerceAtLeast(1L)
                            else (System.currentTimeMillis() - start).coerceAtLeast(1L)
                            if (got > 0) {
                                bps = got * 1000L / ms
                                // 只给首选「高速源」设门槛：达到才直接开下，退化就立刻降级到备用池
                                ok = bps >= minBps
                            }
                        }
                        conn.disconnect()
                    } catch (_: Exception) {
                    }
                    box.add(
                        mapOf(
                            "name" to (names.getOrNull(index) ?: "下载源 ${index + 1}"),
                            "url" to u,
                            "ok" to ok,
                            "bps" to bps,
                            "latencyMs" to (System.currentTimeMillis() - start)
                        )
                    )
                    latch.countDown()
                }
            }
            latch.await(6600, TimeUnit.MILLISECONDS)
            if (done.compareAndSet(false, true)) {
                val sorted = box.sortedByDescending { it["bps"] as Long }
                Handler(Looper.getMainLooper()).post { result.success(mapOf("sources" to sorted)) }
            }
        }
    }

    private fun downloadApk(
        urls: List<String>,
        names: List<String>,
        fileName: String,
        events: MethodChannel,
        result: MethodChannel.Result
    ) {
        thread(start = true) {
            try {
                val dir = File(filesDir, "updates").apply { mkdirs() }
                val safe = fileName.substringAfterLast('/').ifEmpty { "update.apk" }
                val out = File(dir, safe)
                // 按逐级验证排序依次下载：先让最快源充分跑，只有在「连续 5 秒零字节」
                // 或「首轮 20 秒仍不足 256KB」时才降级到下一个备用源，最后 Pages 兜底。
                // 已下载的部分保留在 updates/ 下，换源 / 重启后都按 Range 续传。
                var lastError = "下载失败"
                var ok = false
                for ((index, url) in urls.withIndex()) {
                    if (ok) break
                    emit(events, "source", mapOf(
                        "name" to (names.getOrNull(index) ?: "下载源 ${index + 1}"),
                        "index" to index + 1,
                        "total" to urls.size
                    ))
                    val hasNext = index < urls.size - 1
                    var attempt = 0
                    while (attempt < 2 && !ok) {
                        attempt++
                        try {
                            var offset = if (out.exists()) out.length() else 0L
                            val conn = URL(url).openConnection() as HttpURLConnection
                            conn.connectTimeout = 8000
                            conn.readTimeout = 5000
                            conn.instanceFollowRedirects = true
                            conn.requestMethod = "GET"
                            conn.setRequestProperty("Accept-Encoding", "identity")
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
                            val startAt = System.currentTimeMillis()
                            var lastByteAt = startAt
                            var speedAt = startAt
                            var windowBytes = 0L
                            var switched = false
                            conn.inputStream.use { input ->
                                FileOutputStream(out, append).use { output ->
                                    val buf = ByteArray(128 * 1024)
                                    var lastReport = pos
                                    while (true) {
                                        val n = try {
                                            input.read(buf)
                                        } catch (e: SocketTimeoutException) {
                                            // 连续 4 秒没有任何字节才判定源无响应
                                            if (System.currentTimeMillis() - lastByteAt >= 4000L) {
                                                if (hasNext && attempt == 1) switched = true
                                                break
                                            }
                                            continue
                                        }
                                        if (n < 0) break
                                        output.write(buf, 0, n)
                                        pos += n
                                        windowBytes += n
                                        val now = System.currentTimeMillis()
                                        lastByteAt = now
                                        var bps = 0L
                                        if (now - speedAt >= 800L) {
                                            bps = windowBytes * 1000L / (now - speedAt)
                                            speedAt = now
                                            windowBytes = 0L
                                            emit(events, "speed", mapOf("bps" to bps))
                                        }
                                        if (total > 0 && pos - lastReport > total / 100) {
                                            lastReport = pos
                                            val p = (pos.toDouble() / total).coerceIn(0.0, 1.0)
                                            emit(events, "progress", mapOf(
                                                "progress" to p,
                                                "received" to pos,
                                                "total" to total,
                                                "bps" to bps
                                            ))
                                        }
                                        // 首轮 12 秒宽限，仍不足 384KB 就降级换源
                                        if (hasNext && attempt == 1 &&
                                            now - startAt >= 12000L && pos - offset < 384 * 1024
                                        ) {
                                            switched = true
                                            break
                                        }
                                    }
                                }
                            }
                            conn.disconnect()
                            if (switched) {
                                val nextName = names.getOrNull(index + 1) ?: "下一个下载源"
                                emit(events, "switch", mapOf(
                                    "reason" to "当前源响应慢，正在切换到 $nextName",
                                    "next" to nextName
                                ))
                                lastError = "当前下载源太慢"
                                break // 换下一个源，已下载的部分保留
                            }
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
