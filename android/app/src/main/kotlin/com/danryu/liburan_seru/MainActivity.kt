package com.danryu.liburan_seru

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Jembatan unduhan: halaman web di dalam APK membuat file (PDF
        // itinerary, ekspor trip JSON, dokumen) sebagai blob. Dart
        // meneruskannya ke sini untuk disimpan ke folder Download.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "liburan_seru/files")
            .setMethodCallHandler { call, result ->
                if (call.method == "saveToDownloads") {
                    try {
                        val name = call.argument<String>("name") ?: "unduhan"
                        val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                        val mime = call.argument<String>("mime")
                            ?: "application/octet-stream"
                        result.success(saveToDownloads(name, bytes, mime))
                    } catch (e: Exception) {
                        result.error("SAVE_FAILED", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun saveToDownloads(name: String, bytes: ByteArray, mime: String): String {
        val safeName = name.replace(Regex("[\\\\/:*?\"<>|]"), "-")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                put(MediaStore.Downloads.MIME_TYPE, mime)
                put(
                    MediaStore.Downloads.RELATIVE_PATH,
                    Environment.DIRECTORY_DOWNLOADS + "/Liburan Seru"
                )
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(
                MediaStore.Downloads.EXTERNAL_CONTENT_URI, values
            ) ?: throw IllegalStateException("Gagal membuat file di Download")
            val stream = contentResolver.openOutputStream(uri)
                ?: throw IllegalStateException("Gagal membuka file di Download")
            stream.use { it.write(bytes) }
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            return "Download/Liburan Seru/$safeName"
        }
        // Android 9 ke bawah: simpan di folder Download khusus aplikasi
        // (tanpa izin penyimpanan).
        val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir
        val file = File(dir, safeName)
        file.writeBytes(bytes)
        return file.absolutePath
    }
}
