package com.example.agendador_bronzeamento

import android.app.Activity
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQUEST_PICK_ALARM_SOUND = 4101
        private const val PREVIEW_DURATION_MS = 4000L
        private var active: MainActivity? = null

        fun stopActivePreview() {
            val activity = active ?: return
            if (Looper.myLooper() == Looper.getMainLooper()) {
                activity.stopPreview(notifyFlutter = true)
            } else {
                activity.mainHandler.post { activity.stopPreview(notifyFlutter = true) }
            }
        }
    }

    private var alarmsChannel: MethodChannel? = null
    private var updaterChannel: MethodChannel? = null
    private var pendingSoundPick: MethodChannel.Result? = null
    private var previewPlayer: MediaPlayer? = null
    private var previewActive = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private val stopPreviewTask = Runnable { stopPreview(notifyFlutter = true) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        active = this
        val alarms = BedAlarms(applicationContext)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fabi_bronze/alarms")
        alarmsChannel = channel
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "schedule" -> {
                        alarms.schedule(BedAlarm.from(call.arguments as Map<*, *>))
                        result.success(null)
                    }
                    "cancel" -> {
                        alarms.cancel(call.arguments as Int)
                        result.success(null)
                    }
                    "pending" -> result.success(alarms.pending(call.arguments == true))
                    "ringing" -> result.success(BedAlarmService.current?.ringing.orEmpty())
                    "playing" -> result.success(BedAlarmService.current?.isPlaying == true)
                    "alarmSound" -> result.success(BedAlarmSound.describe(applicationContext))
                    "pickAlarmSound" -> pickAlarmSound(result)
                    "previewAlarmSound" -> result.success(startPreview())
                    "stopAlarmPreview" -> {
                        stopPreview(notifyFlutter = false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                result.error("alarm", error.message, null)
            }
        }

        val updater = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fabi_bronze/updater")
        updaterChannel = updater
        updater.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "info" -> result.success(AppUpdater.appInfo(applicationContext))
                    "canInstall" -> result.success(AppUpdater.canInstall(applicationContext))
                    "openInstallSettings" -> {
                        AppUpdater.openInstallPermission(this)
                        result.success(null)
                    }
                    "clearCache" -> {
                        AppUpdater.clearCache(applicationContext)
                        result.success(null)
                    }
                    "verifySha256" -> {
                        val args = call.arguments as Map<*, *>
                        val path = args["path"] as String
                        val sha256 = args["sha256"] as String
                        Thread {
                            try {
                                val ok = AppUpdater.verifySha256(applicationContext, path, sha256)
                                mainHandler.post {
                                    try {
                                        result.success(ok)
                                    } catch (_: Exception) {
                                    }
                                }
                            } catch (error: Exception) {
                                mainHandler.post {
                                    try {
                                        result.error("updater", error.message, null)
                                    } catch (_: Exception) {
                                    }
                                }
                            }
                        }.start()
                    }
                    "install" -> {
                        AppUpdater.installApk(this, call.arguments as String)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                result.error("updater", error.message, null)
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        alarmsChannel?.setMethodCallHandler(null)
        alarmsChannel = null
        updaterChannel?.setMethodCallHandler(null)
        updaterChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun pickAlarmSound(result: MethodChannel.Result) {
        stopPreview(notifyFlutter = true)
        try {
            pendingSoundPick?.success(null)
        } catch (_: Exception) {
        }
        pendingSoundPick = result
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM)
            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Toque do alarme")
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            putExtra(
                RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI,
                Settings.System.DEFAULT_ALARM_ALERT_URI,
            )
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            putExtra(
                RingtoneManager.EXTRA_RINGTONE_EXISTING_URI,
                BedAlarmSound.savedUri(applicationContext)
                    ?: Settings.System.DEFAULT_ALARM_ALERT_URI,
            )
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQUEST_PICK_ALARM_SOUND)
        } catch (error: Exception) {
            pendingSoundPick = null
            result.error("alarm_sound", error.message, null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK_ALARM_SOUND) return
        val pending = pendingSoundPick ?: return
        pendingSoundPick = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            pending.success(null)
            return
        }
        val picked = if (Build.VERSION.SDK_INT >= 33) {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
        } else {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        }
        if (picked != null && (data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION) != 0) {
            try {
                contentResolver.takePersistableUriPermission(
                    picked,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            } catch (_: SecurityException) {
                // URIs do sistema/MediaStore não usam permissão persistível.
            }
        }
        try {
            BedAlarmSound.save(applicationContext, picked)
            BedAlarmService.current?.reloadSound()
            pending.success(BedAlarmSound.describe(applicationContext))
        } catch (error: Exception) {
            pending.error("alarm_sound", error.message, null)
        }
    }

    private fun startPreview(
        candidates: List<Uri> = BedAlarmSound.candidates(applicationContext),
        index: Int = 0,
    ): Boolean {
        if (index == 0) {
            if (BedAlarmService.current?.ringing?.isNotEmpty() == true) {
                stopPreview(notifyFlutter = false)
                return false
            }
        }
        releasePreviewPlayer()
        if (index >= candidates.size) {
            previewActive = false
            return false
        }
        val audio = MediaPlayer()
        previewPlayer = audio
        previewActive = true
        return try {
            audio.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            audio.setOnErrorListener { failed, _, _ ->
                if (previewPlayer === failed) {
                    if (!startPreview(candidates, index + 1)) {
                        notifyPreviewEnded()
                    }
                }
                true
            }
            audio.setOnCompletionListener { finished ->
                if (previewPlayer === finished) stopPreview(notifyFlutter = true)
            }
            audio.setOnPreparedListener { ready ->
                if (previewPlayer === ready) {
                    try {
                        ready.start()
                        mainHandler.postDelayed(stopPreviewTask, PREVIEW_DURATION_MS)
                    } catch (_: IllegalStateException) {
                        if (!startPreview(candidates, index + 1)) {
                            notifyPreviewEnded()
                        }
                    }
                }
            }
            audio.setDataSource(applicationContext, candidates[index])
            audio.prepareAsync()
            true
        } catch (_: Exception) {
            startPreview(candidates, index + 1)
        }
    }

    private fun releasePreviewPlayer() {
        mainHandler.removeCallbacks(stopPreviewTask)
        val audio = previewPlayer
        previewPlayer = null
        if (audio != null) {
            try {
                audio.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun notifyPreviewEnded() {
        previewActive = false
        try {
            alarmsChannel?.invokeMethod("previewEnded", null)
        } catch (_: Exception) {
        }
    }

    private fun stopPreview(notifyFlutter: Boolean) {
        val wasActive = previewActive || previewPlayer != null
        previewActive = false
        releasePreviewPlayer()
        if (notifyFlutter && wasActive) {
            notifyPreviewEnded()
        }
    }

    override fun onPause() {
        stopPreview(notifyFlutter = true)
        super.onPause()
    }

    override fun onDestroy() {
        if (active === this) active = null
        stopPreview(notifyFlutter = false)
        try {
            pendingSoundPick?.success(null)
        } catch (_: Exception) {
        }
        pendingSoundPick = null
        alarmsChannel = null
        updaterChannel = null
        super.onDestroy()
    }
}
