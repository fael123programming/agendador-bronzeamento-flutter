package com.example.agendador_bronzeamento

import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val PREVIEW_DURATION_MS = 5000L
        private var active: MainActivity? = null

        fun stopActivePreview() {
            val activity = active ?: return
            if (Looper.myLooper() == Looper.getMainLooper()) {
                activity.stopPreview(notifyFlutter = true)
            } else {
                activity.mainHandler.post { activity.stopPreview(notifyFlutter = true) }
            }
        }

        fun notifySessionsChanged(version: Int) {
            val activity = active ?: return
            activity.mainHandler.post {
                try {
                    activity.alarmsChannel?.invokeMethod("sessionsChanged", version)
                } catch (_: Exception) {
                }
            }
        }
    }

    private var alarmsChannel: MethodChannel? = null
    private var updaterChannel: MethodChannel? = null
    private var socialChannel: MethodChannel? = null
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
                    "syncVersion" -> result.success(BedAlarmSync.current(applicationContext))
                    "alarmSound" -> result.success(BedAlarmSound.describe(applicationContext))
                    "listAlarmSounds" -> {
                        Thread {
                            try {
                                val data = BedAlarmSound.list(applicationContext)
                                mainHandler.post {
                                    try {
                                        result.success(data)
                                    } catch (_: Exception) {
                                    }
                                }
                            } catch (error: Exception) {
                                mainHandler.post {
                                    try {
                                        result.error("alarm_sound", error.message, null)
                                    } catch (_: Exception) {
                                    }
                                }
                            }
                        }.start()
                    }
                    "setAlarmSound" -> {
                        stopPreview(notifyFlutter = true)
                        val rawUri = (call.arguments as? String)?.trim()?.takeIf { it.isNotEmpty() }
                        val parsed = rawUri?.let(Uri::parse)
                        BedAlarmSound.save(applicationContext, parsed)
                        BedAlarmService.current?.reloadSound()
                        result.success(BedAlarmSound.describe(applicationContext))
                    }
                    "previewAlarmSound" -> {
                        val candidates = when (val args = call.arguments) {
                            is Map<*, *> -> BedAlarmSound.previewCandidates(
                                applicationContext,
                                uriArg = args["uri"] as? String,
                                useSaved = false,
                            )
                            else -> BedAlarmSound.candidates(applicationContext)
                        }
                        result.success(startPreview(candidates))
                    }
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

        val social = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fabi_bronze/social_share")
        socialChannel = social
        social.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "shareImage" -> {
                        val args = call.arguments as Map<*, *>
                        val path = args["path"] as String
                        val target = args["target"] as String
                        val caption = args["caption"] as? String
                        val format = args["format"] as? String
                        val status = SocialShare.shareImage(this, path, target, caption, format)
                        result.success(status)
                    }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                result.error("social_share", error.message, null)
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        alarmsChannel?.setMethodCallHandler(null)
        alarmsChannel = null
        updaterChannel?.setMethodCallHandler(null)
        updaterChannel = null
        socialChannel?.setMethodCallHandler(null)
        socialChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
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
        alarmsChannel = null
        updaterChannel = null
        socialChannel = null
        super.onDestroy()
    }
}
