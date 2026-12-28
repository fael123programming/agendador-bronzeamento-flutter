package com.example.agendador_bronzeamento

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.File

object SocialShare {
    private const val INSTAGRAM_PKG = "com.instagram.android"
    private const val WHATSAPP_PKG = "com.whatsapp"
    private const val WHATSAPP_BUSINESS_PKG = "com.whatsapp.w4b"
    private const val FACEBOOK_PKG = "com.facebook.katana"
    private const val TIKTOK_PKG = "com.zhiliaoapp.musically"
    private const val TIKTOK_TRILL_PKG = "com.ss.android.ugc.trill"
    private const val TIKTOK_LITE_PKG = "com.zhiliaoapp.musically.go"

    private fun adsDir(activity: Activity): File =
        File(activity.cacheDir, "ads").apply { mkdirs() }

    private fun resolveSafeFile(activity: Activity, rawPath: String): File {
        val dir = adsDir(activity).canonicalFile
        val file = File(rawPath).canonicalFile
        val prefix = dir.path + File.separator
        require(file.path.startsWith(prefix) && file.isFile) {
            "Arquivo de anúncio fora do diretório permitido."
        }
        return file
    }

    private fun grantUri(activity: Activity, pkg: String, uri: Uri) {
        activity.grantUriPermission(
            pkg,
            uri,
            Intent.FLAG_GRANT_READ_URI_PERMISSION,
        )
    }

    private fun buildSendIntent(pkg: String, uri: Uri, caption: String?): Intent =
        Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            setPackage(pkg)
            putExtra(Intent.EXTRA_STREAM, uri)
            if (!caption.isNullOrBlank()) {
                putExtra(Intent.EXTRA_TEXT, caption)
            }
            clipData = ClipData.newRawUri("anuncio", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }

    private fun canHandle(activity: Activity, intent: Intent): Boolean =
        intent.resolveActivity(activity.packageManager) != null

    private fun tryStart(activity: Activity, intent: Intent): Boolean =
        try {
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }

    private fun sendToPackage(
        activity: Activity,
        pkg: String,
        uri: Uri,
        caption: String?,
    ): Boolean {
        val intent = buildSendIntent(pkg, uri, caption)
        if (!canHandle(activity, intent)) return false
        return try {
            grantUri(activity, pkg, uri)
            tryStart(activity, intent)
        } catch (_: SecurityException) {
            false
        } catch (_: IllegalArgumentException) {
            false
        }
    }

    private fun saveToMediaStore(activity: Activity, file: File): String {
        return try {
            val resolver = activity.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, file.name)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(
                        MediaStore.Images.Media.RELATIVE_PATH,
                        Environment.DIRECTORY_PICTURES + "/Fabi Bronze",
                    )
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
            }
            val uri = resolver.insert(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                values,
            ) ?: return "fallback"
            try {
                val stream = resolver.openOutputStream(uri)
                if (stream == null) {
                    try {
                        resolver.delete(uri, null, null)
                    } catch (_: Exception) {
                    }
                    return "fallback"
                }
                stream.use { out ->
                    file.inputStream().use { input -> input.copyTo(out) }
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val done = ContentValues().apply {
                        put(MediaStore.Images.Media.IS_PENDING, 0)
                    }
                    resolver.update(uri, done, null, null)
                }
                "saved"
            } catch (_: Exception) {
                try {
                    resolver.delete(uri, null, null)
                } catch (_: Exception) {
                }
                "fallback"
            }
        } catch (_: Exception) {
            "fallback"
        }
    }

    fun shareImage(
        activity: Activity,
        path: String,
        target: String,
        caption: String?,
        format: String?,
    ): String {
        val file = resolveSafeFile(activity, path)
        if (target == "save_gallery") {
            return saveToMediaStore(activity, file)
        }
        val uri = FileProvider.getUriForFile(
            activity,
            "${activity.packageName}.update_provider",
            file,
        )

        return when (target) {
            "instagram_story" -> {
                if (format == "story") {
                    val storyIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                        setPackage(INSTAGRAM_PKG)
                        setDataAndType(uri, "image/png")
                        putExtra("source_application", activity.packageName)
                        clipData = ClipData.newRawUri("anuncio", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    if (canHandle(activity, storyIntent)) {
                        grantUri(activity, INSTAGRAM_PKG, uri)
                        if (tryStart(activity, storyIntent)) {
                            return "launched"
                        }
                    }
                }
                if (sendToPackage(activity, INSTAGRAM_PKG, uri, caption)) {
                    "launched"
                } else {
                    "not_installed"
                }
            }

            "whatsapp" -> {
                val personalIntent = buildSendIntent(WHATSAPP_PKG, uri, caption)
                val businessIntent = buildSendIntent(WHATSAPP_BUSINESS_PKG, uri, caption)
                val hasPersonal = canHandle(activity, personalIntent)
                val hasBusiness = canHandle(activity, businessIntent)
                when {
                    hasPersonal && hasBusiness -> {
                        grantUri(activity, WHATSAPP_PKG, uri)
                        grantUri(activity, WHATSAPP_BUSINESS_PKG, uri)
                        val chooser = Intent.createChooser(
                            businessIntent,
                            "Enviar pelo WhatsApp",
                        ).apply {
                            putExtra(Intent.EXTRA_INITIAL_INTENTS, arrayOf(personalIntent))
                            clipData = ClipData.newRawUri("anuncio", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        if (tryStart(activity, chooser)) "launched" else "fallback"
                    }
                    hasBusiness -> {
                        grantUri(activity, WHATSAPP_BUSINESS_PKG, uri)
                        if (tryStart(activity, businessIntent)) "launched" else "not_installed"
                    }
                    hasPersonal -> {
                        grantUri(activity, WHATSAPP_PKG, uri)
                        if (tryStart(activity, personalIntent)) "launched" else "not_installed"
                    }
                    else -> "not_installed"
                }
            }

            "facebook_story" -> {
                if (sendToPackage(activity, FACEBOOK_PKG, uri, caption)) {
                    "launched"
                } else {
                    "not_installed"
                }
            }

            "tiktok" -> {
                val packages = listOf(
                    TIKTOK_PKG,
                    TIKTOK_TRILL_PKG,
                    TIKTOK_LITE_PKG,
                )
                if (packages.any { sendToPackage(activity, it, uri, caption) }) {
                    "launched"
                } else {
                    "not_installed"
                }
            }

            else -> "fallback"
        }
    }
}
