package com.stifdev.wristcheck

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val SAF_CHANNEL = "com.stifdev.wristcheck/saf"
        private const val REQUEST_CODE_PICK_SAF_DIR = 47291
        private const val STAGING_DIR_PREFIX = "saf_restore_"
        private const val STALE_STAGING_MS = 60 * 60 * 1000L
    }

    private var pendingDirectoryResult: MethodChannel.Result? = null
    private val safExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SAF_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickDirectoryUri" -> launchSafDirectoryPicker(result)
                    "stageSafDirectory" -> {
                        val uriString = call.argument<String>("uri")
                        if (uriString.isNullOrBlank()) {
                            result.error("invalid_args", "Missing SAF directory URI.", null)
                        } else {
                            stageSafDirectory(uriString, result)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launchSafDirectoryPicker(result: MethodChannel.Result) {
        if (pendingDirectoryResult != null) {
            result.error("already_active", "Directory picker is already active.", null)
            return
        }
        pendingDirectoryResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
            )
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQUEST_CODE_PICK_SAF_DIR)
        } catch (e: Exception) {
            pendingDirectoryResult = null
            result.error(
                "picker_unavailable",
                e.message ?: "Unable to open directory picker.",
                null
            )
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_CODE_PICK_SAF_DIR) {
            val result = pendingDirectoryResult
            pendingDirectoryResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val uri = data.data!!
                try {
                    val readFlag = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
                    if (readFlag != 0) {
                        contentResolver.takePersistableUriPermission(
                            uri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )
                    }
                } catch (_: SecurityException) {
                    // Some providers (e.g. virtual/cloud providers) may not allow persistable grants;
                    // the transient read grant from the activity result still suffices.
                }
                result?.success(uri.toString())
            } else {
                result?.success(null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun stageSafDirectory(uriString: String, result: MethodChannel.Result) {
        safExecutor.execute {
            cleanupStaleStagingDirs()
            val stagingDir = File(
                cacheDir,
                "$STAGING_DIR_PREFIX${System.currentTimeMillis()}_${UUID.randomUUID()}"
            )
            try {
                if (!stagingDir.mkdirs() && !stagingDir.exists()) {
                    throw IOException("Failed to create temporary staging directory.")
                }
                val stagingCanonical = stagingDir.canonicalPath
                val treeUri = Uri.parse(uriString)
                val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
                val childrenUri =
                    DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)

                val projection = arrayOf(
                    DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                    DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                    DocumentsContract.Document.COLUMN_MIME_TYPE
                )

                val thumbRegex = Regex("_thumb\\.png$", RegexOption.IGNORE_CASE)
                val imageExtRegex = Regex("\\.(jpg|jpeg|png)$", RegexOption.IGNORE_CASE)
                val downloadErrors = ArrayList<Map<String, String>>()

                val cursor = contentResolver.query(childrenUri, projection, null, null, null)
                    ?: throw IOException("Unable to list files in selected directory.")

                cursor.use { c ->
                    val docIdIdx =
                        c.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                    val nameIdx =
                        c.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                    val mimeIdx =
                        c.getColumnIndex(DocumentsContract.Document.COLUMN_MIME_TYPE)

                    while (c.moveToNext()) {
                        val docId = if (docIdIdx >= 0) c.getString(docIdIdx) else null
                        val rawName = if (nameIdx >= 0) c.getString(nameIdx) else null
                        val mimeType = if (mimeIdx >= 0) c.getString(mimeIdx) else null

                        if (docId.isNullOrBlank() || rawName.isNullOrBlank()) continue
                        if (mimeType == DocumentsContract.Document.MIME_TYPE_DIR) continue

                        val baseName = File(rawName).name.trim()
                        if (baseName.isEmpty() ||
                            baseName == "." ||
                            baseName == ".." ||
                            baseName.startsWith(".")
                        ) {
                            continue
                        }

                        val outFile = resolveUniqueStagingFile(stagingDir, baseName)
                        if (!outFile.canonicalPath.startsWith("$stagingCanonical${File.separator}")) {
                            continue
                        }

                        val isCandidateImage =
                            !thumbRegex.containsMatchIn(baseName) &&
                                imageExtRegex.containsMatchIn(baseName)

                        if (isCandidateImage) {
                            val childUri =
                                DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                            try {
                                val input = contentResolver.openInputStream(childUri)
                                    ?: throw IOException("Document provider returned null stream.")
                                input.use { stream ->
                                    FileOutputStream(outFile).use { output ->
                                        stream.copyTo(output)
                                    }
                                }
                            } catch (e: Exception) {
                                outFile.delete()
                                downloadErrors.add(
                                    mapOf(
                                        "fileName" to baseName,
                                        "reason" to "Failed to read file from selected folder: ${e.message ?: e.javaClass.simpleName}"
                                    )
                                )
                            }
                        } else {
                            // Create a 0-byte marker so Dart's scanner still records thumbnails
                            // and unsupported files in totalFilesScanned/rejectedFiles without
                            // downloading large non-image files from cloud providers.
                            outFile.createNewFile()
                        }
                    }
                }

                val payload = mapOf(
                    "stagingDir" to stagingDir.absolutePath,
                    "downloadErrors" to downloadErrors
                )
                mainHandler.post { result.success(payload) }
            } catch (e: Exception) {
                stagingDir.deleteRecursively()
                mainHandler.post {
                    result.error(
                        "saf_read_failed",
                        e.message ?: "Failed to read selected directory.",
                        null
                    )
                }
            }
        }
    }

    private fun resolveUniqueStagingFile(stagingDir: File, fileName: String): File {
        var candidate = File(stagingDir, fileName)
        if (!candidate.exists()) return candidate

        val dotIndex = fileName.lastIndexOf('.')
        val stem = if (dotIndex > 0) fileName.substring(0, dotIndex) else fileName
        val ext = if (dotIndex > 0) fileName.substring(dotIndex) else ""
        var suffix = 1
        while (candidate.exists()) {
            candidate = File(stagingDir, "${stem}_$suffix$ext")
            suffix++
        }
        return candidate
    }

    private fun cleanupStaleStagingDirs() {
        try {
            val cutoff = System.currentTimeMillis() - STALE_STAGING_MS
            cacheDir.listFiles()
                ?.filter { it.isDirectory && it.name.startsWith(STAGING_DIR_PREFIX) }
                ?.filter { it.lastModified() < cutoff }
                ?.forEach { it.deleteRecursively() }
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        safExecutor.shutdown()
        super.onDestroy()
    }
}
