package org.mewx.wenku8_flutter.cover_studio

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "org.mewx.wenku_cover_studio/native"
        private const val REQ_PICK_IMAGE = 9101
        private const val REQ_PICK_FONT = 9102
        private const val MAX_IMPORT_BYTES = 32L * 1024L * 1024L
    }

    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingPickType: Int = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        applyHighestRefreshRate()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler(::handleMethodCall)
    }

    override fun onResume() {
        super.onResume()
        applyHighestRefreshRate()
    }

    override fun onDestroy() {
        worker.shutdownNow()
        super.onDestroy()
    }

    private fun applyHighestRefreshRate() {
        try {
            val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val current = activeDisplay.mode
            val best = activeDisplay.supportedModes
                .filter { it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight }
                .maxByOrNull { it.refreshRate }
            if (best != null && best.modeId != window.attributes.preferredDisplayModeId) {
                val attrs = window.attributes
                attrs.preferredDisplayModeId = best.modeId
                window.attributes = attrs
            }
        } catch (_: Throwable) {
        }
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickImage" -> launchGalleryPicker(result)
            "pickFont" -> launchDocumentPicker(REQ_PICK_FONT, "*/*", result)
            "saveToGallery" -> handleSaveToGallery(call, result)
            "shareImage" -> handleShareImage(call, result)
            else -> result.notImplemented()
        }
    }

    private fun launchGalleryPicker(result: MethodChannel.Result) {
        val candidates = buildList {
            // 1. Prefer the OEM System Gallery app (e.g. ColorOS / OPPO 相册)
            add(
                Intent(Intent.ACTION_PICK).apply {
                    setDataAndType(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, "image/*")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                },
            )
            // 2. Fallback to Android 13+ System Photo Picker
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                add(
                    Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                        type = "image/*"
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    },
                )
            }
            // 3. Final fallback to document picker if no gallery is installed
            add(
                Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "image/*"
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                },
            )
        }
        launchWithFallbacks(REQ_PICK_IMAGE, candidates, "无法打开系统相册", result)
    }

    private fun launchDocumentPicker(requestCode: Int, mimeType: String, result: MethodChannel.Result) {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        launchWithFallbacks(requestCode, listOf(intent), "无法打开系统文件选择器", result)
    }

    private fun launchWithFallbacks(
        requestCode: Int,
        intents: List<Intent>,
        errorMessage: String,
        result: MethodChannel.Result,
    ) {
        if (pendingPickResult != null) {
            result.error("busy", "已有正在进行的选择操作", null)
            return
        }
        pendingPickResult = result
        pendingPickType = requestCode
        for (intent in intents) {
            try {
                startActivityForResult(intent, requestCode)
                return
            } catch (_: ActivityNotFoundException) {
                // Try next fallback
            } catch (_: Throwable) {
                // Try next fallback
            }
        }
        pendingPickResult = null
        pendingPickType = 0
        result.error("picker", errorMessage, null)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_PICK_IMAGE || requestCode == REQ_PICK_FONT) {
            val pending = pendingPickResult
            pendingPickResult = null
            pendingPickType = 0
            if (pending == null) return
            val uri = if (resultCode == Activity.RESULT_OK) {
                data?.data ?: data?.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
            } else {
                null
            }
            if (uri == null) {
                pending.success(null)
                return
            }
            worker.execute {
                try {
                    val displayName = queryDisplayName(uri)
                    if (requestCode == REQ_PICK_FONT) {
                        val ext = displayName.substringAfterLast('.', "").lowercase()
                        if (ext != "ttf" && ext != "otf") {
                            postError(pending, "invalid_font", "请选择 .ttf 或 .otf 字体文件")
                            return@execute
                        }
                        val dir = File(filesDir, "custom_fonts").apply { mkdirs() }
                        val safeName = displayName.replace(Regex("[^a-zA-Z0-9._\\-\\u4e00-\\u9fa5]"), "_")
                        val target = File(dir, "${System.currentTimeMillis()}_$safeName")
                        copyUriToFile(uri, target)
                        postSuccess(pending, mapOf("name" to displayName, "path" to target.absolutePath))
                    } else {
                        val dir = File(cacheDir, "picked_images").apply { mkdirs() }
                        val target = File.createTempFile("cover_src_", ".img", dir)
                        copyUriToFile(uri, target)
                        postSuccess(pending, mapOf("name" to displayName, "path" to target.absolutePath))
                    }
                } catch (e: Throwable) {
                    postError(pending, "io_error", e.message ?: "读取文件失败")
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun queryDisplayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val name = cursor.getString(0)
                if (!name.isNullOrBlank()) return name
            }
        }
        return uri.lastPathSegment?.substringAfterLast('/') ?: "未命名文件"
    }

    private fun copyUriToFile(uri: Uri, target: File) {
        contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(target).use { output ->
                val buf = ByteArray(16 * 1024)
                var total = 0L
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    total += n
                    if (total > MAX_IMPORT_BYTES) {
                        target.delete()
                        throw IllegalArgumentException("文件超过 32 MB 限制")
                    }
                    output.write(buf, 0, n)
                }
                output.flush()
            }
        } ?: throw IllegalStateException("无法打开所选文件")
    }

    private fun prepareEncodedBytes(pngBytes: ByteArray, format: String, quality: Int): Pair<ByteArray, String> {
        if (format != "jpg") return pngBytes to "image/png"
        val decoded = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size)
            ?: throw IllegalArgumentException("无法解析封面图像")
        try {
            val out = ByteArrayOutputStream()
            decoded.compress(Bitmap.CompressFormat.JPEG, quality.coerceIn(60, 100), out)
            return out.toByteArray() to "image/jpeg"
        } finally {
            decoded.recycle()
        }
    }

    private fun handleSaveToGallery(call: MethodCall, result: MethodChannel.Result) {
        val rawBytes = call.argument<ByteArray>("bytes")
        val rawName = call.argument<String>("name") ?: "moye_cover"
        val format = (call.argument<String>("format") ?: "png").lowercase()
        val quality = call.argument<Int>("quality") ?: 92
        if (rawBytes == null || rawBytes.isEmpty()) {
            result.error("invalid_input", "导出图片数据为空", null)
            return
        }
        worker.execute {
            try {
                val (encoded, mime) = prepareEncodedBytes(rawBytes, format, quality)
                val ext = if (format == "jpg") "jpg" else "png"
                val baseName = rawName.replace(Regex("[\\\\/:*?\"<>|\\s]+"), "_").take(48).ifEmpty { "moye_cover" }
                val fileName = "${baseName}_${System.currentTimeMillis() % 100000}.$ext"

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                        put(MediaStore.Images.Media.MIME_TYPE, mime)
                        put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/墨页封面")
                        put(MediaStore.Images.Media.IS_PENDING, 1)
                    }
                    val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                        ?: throw IllegalStateException("无法创建系统相册记录")
                    try {
                        contentResolver.openOutputStream(uri)?.use { out ->
                            out.write(encoded)
                            out.flush()
                        } ?: throw IllegalStateException("无法写入系统相册")
                        val publish = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
                        contentResolver.update(uri, publish, null, null)
                    } catch (e: Throwable) {
                        contentResolver.delete(uri, null, null)
                        throw e
                    }
                    postSuccess(result, "相册 / Pictures / 墨页封面 / $fileName")
                } else {
                    @Suppress("DEPRECATION")
                    val dir = File(
                        Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
                        "墨页封面",
                    ).apply { mkdirs() }
                    val file = File(dir, fileName)
                    FileOutputStream(file).use { it.write(encoded); it.flush() }
                    @Suppress("DEPRECATION")
                    sendBroadcast(Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE, Uri.fromFile(file)))
                    postSuccess(result, file.absolutePath)
                }
            } catch (e: Throwable) {
                postError(result, "save_failed", e.message ?: "保存到相册失败")
            }
        }
    }

    private fun handleShareImage(call: MethodCall, result: MethodChannel.Result) {
        val rawBytes = call.argument<ByteArray>("bytes")
        val rawName = call.argument<String>("name") ?: "moye_cover"
        val format = (call.argument<String>("format") ?: "png").lowercase()
        val quality = call.argument<Int>("quality") ?: 92
        if (rawBytes == null || rawBytes.isEmpty()) {
            result.error("invalid_input", "分享图片数据为空", null)
            return
        }
        worker.execute {
            try {
                val (encoded, mime) = prepareEncodedBytes(rawBytes, format, quality)
                val ext = if (format == "jpg") "jpg" else "png"
                val baseName = rawName.replace(Regex("[\\\\/:*?\"<>|\\s]+"), "_").take(40).ifEmpty { "moye_cover" }
                val file = File(cacheDir, "${baseName}_share.$ext")
                FileOutputStream(file).use { it.write(encoded); it.flush() }
                val uri = FileProvider.getUriForFile(this, "${packageName}.fileprovider", file)
                mainHandler.post {
                    try {
                        val shareIntent = Intent(Intent.ACTION_SEND).apply {
                            type = mime
                            putExtra(Intent.EXTRA_STREAM, uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(shareIntent, "分享或发送封面"))
                        result.success(true)
                    } catch (e: Throwable) {
                        result.error("share_failed", e.message ?: "无法打开系统分享", null)
                    }
                }
            } catch (e: Throwable) {
                postError(result, "share_failed", e.message ?: "生成分享文件失败")
            }
        }
    }

    private fun postSuccess(result: MethodChannel.Result, value: Any?) {
        mainHandler.post {
            try {
                result.success(value)
            } catch (_: Throwable) {
            }
        }
    }

    private fun postError(result: MethodChannel.Result, code: String, message: String) {
        mainHandler.post {
            try {
                result.error(code, message, null)
            } catch (_: Throwable) {
            }
        }
    }
}
