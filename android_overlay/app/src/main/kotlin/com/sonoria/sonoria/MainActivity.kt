package com.sonoria.sonoria

import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ContentUris
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.content.ContentValues
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.Size
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.concurrent.thread

class MainActivity : AudioServiceActivity() {
    private val channelName = "sonoria/media"
    private val deleteRequestCode = 4711
    private var pendingResult: MethodChannel.Result? = null
    private var pendingUris: List<Uri> = emptyList()

    // AudioServiceActivity utilise un moteur Flutter partage : configureFlutterEngine
    // n'est alors pas appele. On branche donc notre canal aussi dans onCreate.
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        flutterEngine?.let { setupChannel(it) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setupChannel(flutterEngine)
    }

    private fun setupChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "querySongs" -> thread {
                        try {
                            val list = querySongs()
                            runOnUiThread { result.success(list) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("query", e.message, null) }
                        }
                    }
                    "getArtwork" -> {
                        val id = (call.argument<Number>("id") ?: 0).toLong()
                        thread {
                            val bytes = try { getArtwork(id) } catch (e: Exception) { null }
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                    "deleteSongs" -> {
                        val uris = (call.argument<List<String>>("uris") ?: emptyList()).map { Uri.parse(it) }
                        deleteSongs(uris, result)
                    }
                    "saveToMusic" -> {
                        val path = call.argument<String>("path") ?: ""
                        val name = call.argument<String>("name") ?: "sonoria.mp3"
                        thread {
                            try {
                                val uri = saveToMusic(path, name)
                                runOnUiThread { result.success(uri) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("save", e.message, null) }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun audioCollection() =
        if (Build.VERSION.SDK_INT >= 29)
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        else
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI

    @android.annotation.SuppressLint("NewApi")
    private fun querySongs(): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val collection = audioCollection()
        val cols = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.DATA
        )
        if (Build.VERSION.SDK_INT >= 30) cols.add(MediaStore.Audio.Media.GENRE)
        val projection = cols.toTypedArray()
        val selection =
            "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= 15000"
        val sort = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"
        contentResolver.query(collection, projection, selection, null, sort)?.use { c ->
            val iId = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val iTitle = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val iArtist = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val iAlbum = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val iDur = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val iAdded = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            val iSize = c.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
            val iData = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
            val iGenre = if (Build.VERSION.SDK_INT >= 30) c.getColumnIndex(MediaStore.Audio.Media.GENRE) else -1
            while (c.moveToNext()) {
                val id = c.getLong(iId)
                var artist = c.getString(iArtist) ?: ""
                if (artist == "<unknown>") artist = ""
                var album = c.getString(iAlbum) ?: ""
                if (album == "<unknown>") album = ""
                out.add(
                    mapOf(
                        "id" to id,
                        "uri" to ContentUris.withAppendedId(collection, id).toString(),
                        "title" to (c.getString(iTitle) ?: ""),
                        "artist" to artist,
                        "album" to album,
                        "durationMs" to c.getLong(iDur),
                        "dateAdded" to c.getLong(iAdded),
                        "size" to c.getLong(iSize),
                        "folder" to (c.getString(iData)?.let { File(it).parent } ?: ""),
                        "genre" to (if (iGenre >= 0) (c.getString(iGenre) ?: "") else "")
                    )
                )
            }
        }
        return out
    }

    @android.annotation.SuppressLint("NewApi")
    // Suppression : Android demande toujours une confirmation a l'utilisateur.
    private fun deleteSongs(uris: List<Uri>, result: MethodChannel.Result) {
        if (uris.isEmpty()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT >= 30) {
            val pi = MediaStore.createDeleteRequest(contentResolver, uris)
            pendingResult = result
            startIntentSenderForResult(pi.intentSender, deleteRequestCode, null, 0, 0, 0)
            return
        }
        thread {
            var index = 0
            try {
                while (index < uris.size) {
                    contentResolver.delete(uris[index], null, null)
                    index++
                }
                runOnUiThread { result.success(true) }
            } catch (e: SecurityException) {
                if (Build.VERSION.SDK_INT == 29 && e is RecoverableSecurityException) {
                    val rest = uris.subList(index, uris.size)
                    runOnUiThread {
                        pendingResult = result
                        pendingUris = rest
                        startIntentSenderForResult(e.userAction.actionIntent.intentSender, deleteRequestCode, null, 0, 0, 0)
                    }
                } else {
                    runOnUiThread { result.success(false) }
                }
            } catch (e: Exception) {
                runOnUiThread { result.success(false) }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == deleteRequestCode) {
            val res = pendingResult
            pendingResult = null
            if (res == null) return
            if (Build.VERSION.SDK_INT >= 30) {
                res.success(resultCode == Activity.RESULT_OK)
            } else if (resultCode == Activity.RESULT_OK) {
                deleteSongs(pendingUris, res)
            } else {
                res.success(false)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun getArtwork(id: Long): ByteArray? {
        val uri = ContentUris.withAppendedId(audioCollection(), id)
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(this, uri)
            val embedded = retriever.embeddedPicture
            if (embedded != null) return embedded
        } catch (e: Exception) {
            // on essaie la miniature du systeme
        } finally {
            try { retriever.release() } catch (e: Exception) {}
        }
        if (Build.VERSION.SDK_INT >= 29) {
            try {
                val bmp = contentResolver.loadThumbnail(uri, Size(600, 600), null)
                val stream = ByteArrayOutputStream()
                bmp.compress(Bitmap.CompressFormat.JPEG, 90, stream)
                return stream.toByteArray()
            } catch (e: Exception) {
                return null
            }
        }
        return null
    }

    private fun saveToMusic(path: String, name: String): String {
        val src = File(path)
        if (Build.VERSION.SDK_INT >= 29) {
            val values = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, name)
                put(MediaStore.Audio.Media.MIME_TYPE, "audio/mpeg")
                put(MediaStore.Audio.Media.RELATIVE_PATH, "Music/Sonoria")
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }
            val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val uri = contentResolver.insert(collection, values)
                ?: throw Exception("Impossible de creer le fichier")
            contentResolver.openOutputStream(uri)?.use { os ->
                src.inputStream().use { it.copyTo(os) }
            }
            values.clear()
            values.put(MediaStore.Audio.Media.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            return uri.toString()
        } else {
            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC), "Sonoria")
            dir.mkdirs()
            val dest = File(dir, name)
            src.copyTo(dest, overwrite = true)
            MediaScannerConnection.scanFile(this, arrayOf(dest.absolutePath), arrayOf("audio/mpeg"), null)
            return dest.absolutePath
        }
    }
}
