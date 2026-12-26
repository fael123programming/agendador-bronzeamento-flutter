package com.example.agendador_bronzeamento

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import java.io.File
import java.security.MessageDigest

object AppUpdater {
    fun updatesDir(context: Context): File =
        File(context.cacheDir, "updates").apply { mkdirs() }

    fun appInfo(context: Context): Map<String, Any> {
        val info = if (Build.VERSION.SDK_INT >= 33) {
            context.packageManager.getPackageInfo(
                context.packageName,
                PackageManager.PackageInfoFlags.of(0),
            )
        } else {
            @Suppress("DEPRECATION")
            context.packageManager.getPackageInfo(context.packageName, 0)
        }
        return mapOf(
            "version" to (info.versionName ?: ""),
            "build" to PackageInfoCompat.getLongVersionCode(info),
            "abis" to Build.SUPPORTED_ABIS.toList(),
            "updatesDir" to updatesDir(context).absolutePath,
        )
    }

    fun canInstall(context: Context): Boolean =
        Build.VERSION.SDK_INT < 26 || context.packageManager.canRequestPackageInstalls()

    fun openInstallPermission(activity: Activity) {
        if (Build.VERSION.SDK_INT < 26) return
        val pkg = Uri.parse("package:${activity.packageName}")
        try {
            activity.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, pkg),
            )
        } catch (_: Exception) {
            activity.startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg),
            )
        }
    }

    fun clearCache(context: Context) {
        val dir = File(context.cacheDir, "updates")
        if (!dir.exists()) return
        dir.listFiles()?.forEach { file ->
            try {
                file.delete()
            } catch (_: Exception) {
            }
        }
    }

    private fun resolveInsideUpdates(context: Context, path: String): File {
        val root = updatesDir(context).canonicalFile
        val target = File(path).canonicalFile
        val prefix = root.path + File.separator
        require(target.path.startsWith(prefix)) { "Arquivo fora da pasta de atualizações" }
        require(target.isFile && target.length() > 0) { "Arquivo de atualização inválido" }
        return target
    }

    fun verifySha256(context: Context, path: String, expectedHex: String): Boolean {
        val expected = expectedHex.trim().lowercase()
        if (expected.length != 64) return false
        val file = resolveInsideUpdates(context, path)
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { stream ->
            val buffer = ByteArray(65536)
            while (true) {
                val read = stream.read(buffer)
                if (read <= 0) break
                digest.update(buffer, 0, read)
            }
        }
        val actual = digest.digest().joinToString("") { "%02x".format(it) }
        return actual == expected
    }

    fun installApk(activity: Activity, path: String) {
        val file = resolveInsideUpdates(activity, path)
        val uri = FileProvider.getUriForFile(
            activity,
            "${activity.packageName}.update_provider",
            file,
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        activity.startActivity(intent)
    }
}
