package com.room206.room206_app

import android.app.PictureInPictureParams
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import android.util.Rational
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.room206.app/native"
    private var methodChannel: MethodChannel? = null
    private var isVideoPlaying = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "setVideoPlaying" -> {
                    isVideoPlaying = call.argument<Boolean>("playing") ?: false
                    result.success(true)
                }

                "enterPip" -> {
                    val width = call.argument<Int>("width") ?: 16
                    val height = call.argument<Int>("height") ?: 9
                    result.success(enterPipMode(width, height))
                }

                "launchExternalPlayer" -> {
                    val url = call.argument<String>("url") ?: ""
                    val title = call.argument<String>("title") ?: "Room 206"
                    val subtitleUrl = call.argument<String>("subtitleUrl")
                    val target = call.argument<String>("target") ?: "chooser"
                    val headers = call.argument<Map<String, String>>("headers") ?: emptyMap()
                    val positionMs = call.argument<Number>("positionMs")?.toInt() ?: 0
                    val isLocal = call.argument<Boolean>("isLocal") ?: false
                    val ok = launchExternalPlayer(url, title, subtitleUrl, target, headers, positionMs, isLocal)
                    result.success(ok)
                }

                "isAppInstalled" -> {
                    val pkg = call.argument<String>("package") ?: ""
                    result.success(isPackageInstalled(pkg))
                }

                "castMedia" -> {
                    val url = call.argument<String>("url") ?: ""
                    val title = call.argument<String>("title") ?: "Room 206"
                    result.success(openCastOptions(url, title))
                }

                "getDownloadsDir" -> {
                    val dir = getRoom206DownloadsDir()
                    result.success(dir.absolutePath)
                }

                "scanFile" -> {
                    val path = call.argument<String>("path") ?: ""
                    if (path.isNotEmpty()) {
                        MediaScannerConnection.scanFile(this, arrayOf(path), null, null)
                    }
                    result.success(true)
                }

                "listDownloadedFiles" -> {
                    result.success(listRoom206Downloads())
                }

                "installApk" -> {
                    val path = call.argument<String>("path") ?: ""
                    result.success(installApkFile(path))
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (isVideoPlaying && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            enterPipMode(16, 9)
        }
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        methodChannel?.invokeMethod("onPipChanged", isInPictureInPictureMode)
    }

    private fun enterPipMode(width: Int, height: Int): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            return try {
                val safeW = if (width > 0) width else 16
                val safeH = if (height > 0) height else 9
                val params = PictureInPictureParams.Builder()
                    .setAspectRatio(Rational(safeW, safeH))
                    .build()
                enterPictureInPictureMode(params)
            } catch (_: Exception) {
                false
            }
        }
        return false
    }

    private fun isPackageInstalled(pkg: String): Boolean {
        return try {
            packageManager.getPackageInfo(pkg, 0)
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    private fun launchExternalPlayer(
        url: String,
        title: String,
        subtitleUrl: String?,
        target: String,
        headers: Map<String, String>,
        positionMs: Int,
        isLocal: Boolean
    ): Boolean {
        if (url.isBlank()) return false
        val uri: Uri = if (isLocal || (!url.startsWith("http://") && !url.startsWith("https://"))) {
            val file = File(url.removePrefix("file://"))
            if (file.exists()) {
                FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            } else {
                Uri.parse(url)
            }
        } else {
            Uri.parse(url)
        }

        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "video/*")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            putExtra("title", title)
            putExtra("name", title)
            if (positionMs > 0) {
                putExtra("position", positionMs)
                putExtra("return_result", true)
            }
            if (!subtitleUrl.isNullOrBlank()) {
                val subUri = Uri.parse(subtitleUrl)
                putExtra("subtitles_location", subtitleUrl)
                putExtra("subs", arrayOf(subUri))
                putExtra("subs.enable", arrayOf(subUri))
            }
            if (headers.isNotEmpty()) {
                val pairs = ArrayList<String>()
                headers.forEach { (k, v) ->
                    pairs.add(k)
                    pairs.add(v)
                }
                putExtra("headers", pairs.toTypedArray())
            }
        }

        return try {
            when (target) {
                "vlc" -> {
                    intent.setPackage("org.videolan.vlc")
                    startActivity(intent)
                }
                "playit" -> {
                    intent.setPackage("com.playit.videoplayer")
                    startActivity(intent)
                }
                else -> {
                    val chooser = Intent.createChooser(intent, "Play with...")
                    chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(chooser)
                }
            }
            true
        } catch (_: ActivityNotFoundException) {
            try {
                // Fallback to system chooser if requested app is not installed
                intent.setPackage(null)
                val chooser = Intent.createChooser(intent, "Open with video player")
                chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(chooser)
                true
            } catch (_: Exception) {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun openCastOptions(url: String, title: String): Boolean {
        return try {
            val castSettings = Intent(Settings.ACTION_CAST_SETTINGS)
            castSettings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(castSettings)
            true
        } catch (_: Exception) {
            try {
                val share = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(Uri.parse(url), "video/*")
                    putExtra("title", title)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(Intent.createChooser(share, "Cast / Play on external device"))
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun getRoom206DownloadsDir(): File {
        val publicDownloads = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        val roomDir = File(publicDownloads, "Room 206")
        if (!roomDir.exists()) {
            roomDir.mkdirs()
        }
        return if (roomDir.exists() && roomDir.canWrite()) {
            roomDir
        } else {
            val fallback = File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir, "Room 206")
            if (!fallback.exists()) fallback.mkdirs()
            fallback
        }
    }

    private fun listRoom206Downloads(): List<Map<String, Any>> {
        val exts = setOf("mp4", "mkv", "webm", "avi", "mov", "m4v")
        val results = mutableListOf<Map<String, Any>>()
        val dirs = mutableSetOf<File>()
        dirs.add(File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Room 206"))
        getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)?.let { dirs.add(File(it, "Room 206")) }

        val seenPaths = mutableSetOf<String>()
        for (dir in dirs) {
            if (!dir.exists() || !dir.isDirectory) continue
            dir.listFiles()?.forEach { file ->
                if (file.isFile && exts.contains(file.extension.lowercase()) && seenPaths.add(file.absolutePath)) {
                    results.add(
                        mapOf(
                            "name" to file.nameWithoutExtension,
                            "fileName" to file.name,
                            "path" to file.absolutePath,
                            "size" to file.length(),
                            "modifiedMs" to file.lastModified()
                        )
                    )
                }
            }
        }
        return results.sortedByDescending { it["modifiedMs"] as Long }
    }

    private fun installApkFile(path: String): Boolean {
        val file = File(path)
        if (!file.exists()) return false
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
