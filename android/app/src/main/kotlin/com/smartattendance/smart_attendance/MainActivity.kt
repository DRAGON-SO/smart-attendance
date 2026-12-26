package com.smartattendance.smart_attendance

import android.content.ContentValues
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.media.MediaMetadataRetriever
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors
import kotlin.math.min

class MainActivity : FlutterActivity() {
    private val channelName = "com.smartattendance/media"
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "getVideoMetadata" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.error("INVALID_ARGS", "Missing video path", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val retriever = MediaMetadataRetriever()
                        try {
                            retriever.setDataSource(path)
                            val durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
                            val width = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
                            val height = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
                            val rotation = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
                            mainHandler.post {
                                result.success(mapOf(
                                    "durationMs" to durationMs,
                                    "width" to width,
                                    "height" to height,
                                    "rotation" to rotation
                                ))
                            }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("VIDEO_META_ERROR", e.localizedMessage, null)
                            }
                        } finally {
                            try { retriever.release() } catch (_: Exception) {}
                        }
                    }
                }

                "extractVideoFrame" -> {
                    val path = call.argument<String>("path")
                    val timeMs = call.argument<Number>("timeMs")?.toLong() ?: 0L
                    val outPath = call.argument<String>("outPath")
                    val maxDim = call.argument<Int>("maxDim") ?: 1080
                    if (path == null || outPath == null) {
                        result.error("INVALID_ARGS", "Missing path or outPath", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val retriever = MediaMetadataRetriever()
                        try {
                            retriever.setDataSource(path)
                            val frame = retriever.getFrameAtTime(timeMs * 1000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                                ?: retriever.getFrameAtTime(timeMs * 1000L, MediaMetadataRetriever.OPTION_CLOSEST)
                            if (frame == null) {
                                mainHandler.post { result.success(null) }
                                return@execute
                            }
                            val scaled = scaleBitmapIfNeeded(frame, maxDim)
                            val outFile = File(outPath)
                            outFile.parentFile?.mkdirs()
                            FileOutputStream(outFile).use { fos ->
                                scaled.compress(Bitmap.CompressFormat.JPEG, 88, fos)
                            }
                            if (scaled !== frame) scaled.recycle()
                            frame.recycle()
                            mainHandler.post { result.success(outFile.absolutePath) }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("FRAME_ERROR", e.localizedMessage, null)
                            }
                        } finally {
                            try { retriever.release() } catch (_: Exception) {}
                        }
                    }
                }

                "renderPdfPages" -> {
                    val path = call.argument<String>("path")
                    val outDir = call.argument<String>("outDir")
                    val maxPages = call.argument<Int>("maxPages") ?: 10
                    if (path == null || outDir == null) {
                        result.error("INVALID_ARGS", "Missing path or outDir", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        var fd: ParcelFileDescriptor? = null
                        var renderer: PdfRenderer? = null
                        try {
                            val file = File(path)
                            fd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
                            renderer = PdfRenderer(fd)
                            val dir = File(outDir)
                            dir.mkdirs()
                            val count = min(renderer.pageCount, maxPages)
                            val paths = mutableListOf<String>()
                            for (i in 0 until count) {
                                val page = renderer.openPage(i)
                                val scale = 2.0f
                                val w = (page.width * scale).toInt().coerceAtMost(1800)
                                val h = (page.height * scale).toInt().coerceAtMost(2400)
                                val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                                bitmap.eraseColor(Color.WHITE)
                                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                page.close()
                                val outFile = File(dir, "pdf_page_$i.jpg")
                                FileOutputStream(outFile).use { fos ->
                                    bitmap.compress(Bitmap.CompressFormat.JPEG, 90, fos)
                                }
                                bitmap.recycle()
                                paths.add(outFile.absolutePath)
                            }
                            mainHandler.post { result.success(paths) }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("PDF_RENDER_ERROR", e.localizedMessage, null)
                            }
                        } finally {
                            try { renderer?.close() } catch (_: Exception) {}
                            try { fd?.close() } catch (_: Exception) {}
                        }
                    }
                }

                "savePdfToDownloads" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "attendance_report.pdf"
                    if (bytes == null) {
                        result.error("INVALID_ARGS", "Missing PDF bytes", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        try {
                            val savedLocation: String
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                val values = ContentValues().apply {
                                    put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                                    put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                                    put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/SmartAttendance")
                                    put(MediaStore.Downloads.IS_PENDING, 1)
                                }
                                val resolver = contentResolver
                                val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                                    ?: throw IllegalStateException("Could not create MediaStore entry")
                                resolver.openOutputStream(uri)?.use { it.write(bytes) }
                                    ?: throw IllegalStateException("Could not open output stream")
                                values.clear()
                                values.put(MediaStore.Downloads.IS_PENDING, 0)
                                resolver.update(uri, values, null, null)
                                savedLocation = "Downloads/SmartAttendance/$fileName"
                            } else {
                                @Suppress("DEPRECATION")
                                val downloadsDir = File(
                                    Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                                    "SmartAttendance"
                                )
                                downloadsDir.mkdirs()
                                val outFile = File(downloadsDir, fileName)
                                FileOutputStream(outFile).use { it.write(bytes) }
                                savedLocation = outFile.absolutePath
                            }
                            mainHandler.post { result.success(savedLocation) }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("SAVE_ERROR", e.localizedMessage, null)
                            }
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun scaleBitmapIfNeeded(src: Bitmap, maxDim: Int): Bitmap {
        val w = src.width
        val h = src.height
        val longest = maxOf(w, h)
        if (longest <= maxDim) return src
        val ratio = maxDim.toFloat() / longest.toFloat()
        val newW = (w * ratio).toInt().coerceAtLeast(1)
        val newH = (h * ratio).toInt().coerceAtLeast(1)
        return Bitmap.createScaledBitmap(src, newW, newH, true)
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }
}
