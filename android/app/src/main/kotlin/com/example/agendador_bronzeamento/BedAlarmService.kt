package com.example.agendador_bronzeamento

import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat

// Um único reprodutor evita misturar sons. Cada maca mantém seu próprio
// aviso, e só a confirmação da última pendência encerra o serviço.
class BedAlarmService : Service() {
    companion object {
        private const val CHANNEL = "viradas_v1"
        var current: BedAlarmService? = null
            private set
    }

    private var player: MediaPlayer? = null
    private var foregroundId: Int? = null
    private val displayed = mutableSetOf<Int>()
    val isPlaying: Boolean
        get() = player?.let { it.isLooping && it.isPlaying } == true
    val ringing: List<Int>
        get() = if (player != null) displayed.toList() else emptyList()

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        current = this
        return if (refresh()) START_STICKY else START_NOT_STICKY
    }

    fun refresh(): Boolean {
        // Um alarme pode ter sido cancelado após o Android enfileirar o start.
        val now = System.currentTimeMillis()
        val due = BedAlarms(this).all().filter { it.at <= now }.sortedBy { it.at }
        val manager = getSystemService(NotificationManager::class.java)
        if (due.isEmpty() || !manager.areNotificationsEnabled()) return stopAlarm()
        // O canal pode ter sido silenciado depois de a virada começar.
        if (Build.VERSION.SDK_INT >= 26) {
            val channel = manager.getNotificationChannel(CHANNEL) ?: return stopAlarm()
            if (channel.importance == NotificationManager.IMPORTANCE_NONE) return stopAlarm()
            if (channel.importance < NotificationManager.IMPORTANCE_DEFAULT || channel.sound == null) {
                return notifyOnce(due, silent = true)
            }
        }
        val first = due.first()
        if (foregroundId != first.id) {
            try {
                startForeground(first.id, notification(first))
            } catch (error: RuntimeException) {
                // Uma mudança de permissão também pode impedir a promoção do serviço.
                Log.w("BedAlarms", "Serviço de alarme indisponível", error)
                return notifyOnce(due)
            }
            foregroundId = first.id
            displayed.add(first.id)
        }
        for (alarm in due.drop(1)) {
            if (displayed.add(alarm.id)) manager.notify(alarm.id, notification(alarm))
        }
        displayed.retainAll(due.map { it.id }.toSet())
        if (player == null) play()
        return true
    }

    private fun stopAlarm(): Boolean {
        releaseAudio()
        stopForeground(STOP_FOREGROUND_REMOVE)
        foregroundId = null
        displayed.clear()
        stopSelf()
        return false
    }

    private fun notifyOnce(alarms: List<BedAlarm>, silent: Boolean = false): Boolean {
        stopAlarm()
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.areNotificationsEnabled()) {
            for (alarm in alarms) manager.notify(alarm.id, notification(alarm, silent))
        }
        return false
    }

    private fun notification(alarm: BedAlarm, silent: Boolean = true) =
        NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_wb_sunny)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentTitle(alarm.title)
            .setContentText(alarm.body)
            .setContentIntent(alarm.open(this))
            .addAction(0, alarm.label, alarm.open(this, confirm = true))
            .setOngoing(true)
            .setAutoCancel(false)
            .apply {
                if (!silent && Build.VERSION.SDK_INT < 26) {
                    setSound(Settings.System.DEFAULT_NOTIFICATION_URI)
                }
            }
            .setSilent(silent)
            .build()

    fun reloadSound() {
        if (player != null) {
            releaseAudio()
            play()
        }
    }

    private fun play(
        candidates: List<Uri> = BedAlarmSound.candidates(this),
        index: Int = 0,
    ) {
        if (index == 0) MainActivity.stopActivePreview()
        if (index >= candidates.size) {
            // Se nenhum toque carregar, preserve o aviso sonoro comum.
            notifyOnce(BedAlarms(this).all().filter { it.id in displayed })
            return
        }
        val uri = candidates[index]
        try {
            val audio = MediaPlayer()
            player = audio
            audio.setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build())
            audio.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            audio.setOnErrorListener { failed, what, extra ->
                Log.w("BedAlarms", "Erro de áudio: $what/$extra")
                if (player === failed) recoverAudio(candidates, index)
                true
            }
            audio.setOnPreparedListener { ready ->
                if (player === ready) {
                    try {
                        ready.isLooping = true
                        ready.start()
                    } catch (error: IllegalStateException) {
                        Log.w("BedAlarms", "Falha ao iniciar o toque", error)
                        recoverAudio(candidates, index)
                    }
                }
            }
            audio.setDataSource(this, uri)
            audio.prepareAsync()
        } catch (error: Exception) {
            Log.w("BedAlarms", "Toque indisponível", error)
            recoverAudio(candidates, index)
        }
    }

    private fun recoverAudio(candidates: List<Uri>, index: Int) {
        releaseAudio()
        play(candidates, index + 1)
    }

    private fun releaseAudio() {
        val audio = player
        player = null
        audio?.release()
    }

    override fun onDestroy() {
        if (current === this) current = null
        releaseAudio()
        super.onDestroy()
    }
}
