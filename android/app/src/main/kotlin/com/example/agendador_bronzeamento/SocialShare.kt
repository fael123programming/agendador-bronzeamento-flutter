package com.example.agendador_bronzeamento

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import java.io.File

object SocialShare {
    private const val INSTAGRAM_PKG = "com.instagram.android"
    private const val WHATSAPP_PKG = "com.whatsapp"
    private const val WHATSAPP_BUSINESS_PKG = "com.whatsapp.w4b"
    private const val FACEBOOK_PKG = "com.facebook.katana"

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
        grantUri(activity, pkg, uri)
        return tryStart(activity, intent)
    }

    fun shareImage(
        activity: Activity,
        path: String,
        target: String,
        caption: String?,
        format: String?,
    ): String {
        val file = resolveSafeFile(activity, path)
        val uri = FileProvider.getUriForFile(
            activity,
            "${activity.packageName}.update_provider",
            file,
        )

        return when (target) {
            "instagram_story" -> {
                if (format != "square") {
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
                // O intent com.facebook.stories.ADD_TO_STORY exige um Meta App ID
                // numérico registrado; ACTION_SEND abre diretamente o seletor
                // nativo do Facebook (Story / Feed / Reels) sem SDK externo.
                if (sendToPackage(activity, FACEBOOK_PKG, uri, caption)) {
                    "launched"
                } else {
                    "not_installed"
                }
            }

            else -> "fallback"
        }
    }
}
