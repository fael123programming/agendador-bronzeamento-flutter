package com.example.agendador_bronzeamento

import android.app.Notification
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat

// Um único reprodutor evita misturar sons. Cada maca mantém seu próprio
// aviso, e só a confirmação da última pendência encerra o serviço.
class BedAlarmService : Service() {
    companion object {
        internal const val CHANNEL = "viradas_v1"
        @Volatile
        var current: BedAlarmService? = null
            private set

        internal fun buildNotification(
            context: Context,
            alarm: BedAlarm,
            silent: Boolean = true,
        ): Notification {
            val builder = NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_wb_sunny)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setContentTitle(alarm.title)
                .setContentText(alarm.body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(alarm.body))
                .setContentIntent(alarm.open(context))
                .setOngoing(true)
                .setAutoCancel(false)
                .setOnlyAlertOnce(true)

            if (alarm.action == "next" && alarm.shorterLabel != null) {
                builder.addAction(
                    NotificationCompat.Action.Builder(
                        0,
                        alarm.shorterLabel,
                        alarm.adjustNextInBackground(context, longer = false),
                    )
                        .setAuthenticationRequired(false)
                        .setShowsUserInterface(false)
                        .build(),
                )
            }

            builder.addAction(
                NotificationCompat.Action.Builder(
                    0,
                    alarm.label,
                    alarm.confirmInBackground(context),
                )
                    .setAuthenticationRequired(false)
                    .setShowsUserInterface(false)
                    .build(),
            )

            if (alarm.action == "next" && alarm.longerLabel != null) {
                builder.addAction(
                    NotificationCompat.Action.Builder(
                        0,
                        alarm.longerLabel,
                        alarm.adjustNextInBackground(context, longer = true),
                    )
                        .setAuthenticationRequired(false)
                        .setShowsUserInterface(false)
                        .build(),
                )
            }

            if (!silent && Build.VERSION.SDK_INT < 26) {
                builder.setSound(Settings.System.DEFAULT_NOTIFICATION_URI)
            }
            return builder.setSilent(silent).build()
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var foregroundId: Int? = null
    private val displayed = mutableSetOf<Int>()
    private val displayedContent = mutableMapOf<Int, String>()
    @Volatile
    private var ringingSnapshot: List<Int> = emptyList()
    val isPlaying: Boolean
        get() = player?.let { it.isLooping && it.isPlaying } == true
    val ringing: List<Int>
        get() = ringingSnapshot

    private fun updateRingingSnapshot() {
        ringingSnapshot = if (player != null) displayed.toList() else emptyList()
    }

    fun refreshOnMain(after: (() -> Unit)? = null) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            refresh()
            after?.invoke()
        } else {
            mainHandler.post {
                if (current === this) refresh()
                after?.invoke()
            }
        }
    }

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
        val firstContent = first.data.toString()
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
            displayedContent[first.id] = firstContent
        } else if (displayedContent[first.id] != firstContent) {
            manager.notify(first.id, notification(first))
            displayedContent[first.id] = firstContent
        }
        for (alarm in due.drop(1)) {
            val content = alarm.data.toString()
            if (displayed.add(alarm.id) || displayedContent[alarm.id] != content) {
                manager.notify(alarm.id, notification(alarm))
                displayedContent[alarm.id] = content
            }
        }
        val activeIds = due.map { it.id }.toSet()
        val staleIds = displayed.filter { it !in activeIds }
        displayed.retainAll(activeIds)
        displayedContent.keys.retainAll(activeIds)
        for (staleId in staleIds) {
            manager.cancel(staleId)
        }
        if (player == null) play()
        updateRingingSnapshot()
        return true
    }

    private fun stopAlarm(): Boolean {
        releaseAudio()
        stopForeground(STOP_FOREGROUND_REMOVE)
        foregroundId = null
        displayed.clear()
        displayedContent.clear()
        ringingSnapshot = emptyList()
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

    private fun notification(alarm: BedAlarm, silent: Boolean = true): Notification =
        buildNotification(this, alarm, silent)

    fun reloadSound() {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { if (current === this) reloadSound() }
            return
        }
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
            updateRingingSnapshot()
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
        ringingSnapshot = emptyList()
        audio?.release()
    }

    override fun onDestroy() {
        if (current === this) current = null
        releaseAudio()
        super.onDestroy()
    }
}
