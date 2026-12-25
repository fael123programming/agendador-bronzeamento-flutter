package com.example.agendador_bronzeamento

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import org.json.JSONObject

object BedAlarmSound {
    private const val PREFS = "bed_alarm_prefs"
    private const val KEY_TONE_URI = "tone_uri"

    fun savedUri(context: Context): Uri? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_TONE_URI, null)
            ?.takeIf { it.isNotBlank() }
            ?.let(Uri::parse)

    fun save(context: Context, uri: Uri?) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val editor = prefs.edit()
        if (uri == null ||
            uri == Uri.EMPTY ||
            uri.toString().isBlank() ||
            uri == Settings.System.DEFAULT_ALARM_ALERT_URI
        ) {
            editor.remove(KEY_TONE_URI)
        } else {
            editor.putString(KEY_TONE_URI, uri.toString())
        }
        check(editor.commit()) { "Falha ao salvar o toque do alarme" }
    }

    fun defaultAlarmUri(context: Context): Uri =
        try {
            RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_ALARM)
        } catch (_: Exception) {
            null
        } ?: Settings.System.DEFAULT_ALARM_ALERT_URI

    fun candidates(context: Context): List<Uri> = listOfNotNull(
        savedUri(context),
        defaultAlarmUri(context),
        Settings.System.DEFAULT_ALARM_ALERT_URI,
        Settings.System.DEFAULT_NOTIFICATION_URI,
    ).distinct()

    fun describe(context: Context): Map<String, Any?> {
        val saved = savedUri(context)
        val uri = saved ?: defaultAlarmUri(context)
        val title = try {
            RingtoneManager.getRingtone(context, uri)
                ?.getTitle(context)
                ?.takeIf { it.isNotBlank() }
        } catch (_: Exception) {
            null
        }
        return mapOf(
            "custom" to (saved != null),
            "title" to title,
        )
    }
}

// Apenas os campos do alerta. Dados da cliente e o histórico ficam no SQLite.
class BedAlarm(val data: JSONObject) {
    val id = data.get("id") as Int
    val at = data.get("at").toString().toLong()
    val payload = data.get("payload") as String
    val title = data.get("title") as String
    val body = data.get("body") as String
    val action = data.get("action") as String
    val label = data.get("label") as String

    init {
        // Mesmo contrato de Session.alarmId e Session.payload. Um registro
        // incoerente não produziria uma ação que o controlador pudesse aceitar.
        val parts = payload.split('/')
        require(parts.size == 4 && parts[0] == "maca")
        val session = parts[1].toInt()
        val turn = parts[2].toInt()
        val deadline = parts[3].toLong()
        require(session > 0 && turn in 1..4 && id.toLong() == session * 4L + turn)
        require(deadline > 0 && at == (deadline - 1) / 1000 + 1)
        require(action == "finish" || (action == "next" && turn < 4))
        require(title.isNotBlank() && body.isNotBlank() && label.isNotBlank())
    }

    companion object {
        fun from(map: Map<*, *>) = BedAlarm(JSONObject(map))
    }

    // O plugin flutter_local_notifications entrega estes intents ao mesmo
    // callback em primeiro plano ou na abertura a frio. Só o controlador
    // confirma a virada e cancela o alerta depois de persistir a mudança.
    fun open(context: Context, confirm: Boolean = false): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            action = if (confirm) "SELECT_FOREGROUND_NOTIFICATION" else "SELECT_NOTIFICATION"
            putExtra("notificationId", id)
            putExtra("payload", payload)
            if (confirm) putExtra("actionId", this@BedAlarm.action)
        }
        return PendingIntent.getActivity(context, id, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }
}

class BedAlarms(private val context: Context) {
    private val manager = context.getSystemService(AlarmManager::class.java)
    private val store = context.getSharedPreferences("bed_alarms", Context.MODE_PRIVATE)

    fun all(): List<BedAlarm> = store.all.mapNotNull { (key, value) ->
        try {
            val alarm = BedAlarm(JSONObject(value as String))
            require(key == alarm.id.toString())
            alarm
        } catch (_: Exception) {
            Log.w("BedAlarms", "Registro de alarme inválido")
            null
        }
    }

    fun pending(includeRinging: Boolean): Map<Int, String> {
        val now = System.currentTimeMillis()
        return all().filter { includeRinging || it.at > now }.associate { it.id to it.payload }
    }

    private fun operation(id: Int): PendingIntent {
        val intent = Intent(context, BedAlarmService::class.java)
        return if (Build.VERSION.SDK_INT >= 26) {
            PendingIntent.getForegroundService(context, id, intent, PendingIntent.FLAG_IMMUTABLE)
        } else {
            PendingIntent.getService(context, id, intent, PendingIntent.FLAG_IMMUTABLE)
        }
    }

    // commit pode atualizar a cópia em memória mesmo quando a gravação falha.
    // Só remova o registro anterior se o armazenamento e o Android aceitarem.
    private fun update(id: Int, value: String?, operation: () -> Unit) {
        val key = id.toString()
        val previous = store.all[key] as? String
        if (previous == value) return operation()
        try {
            check(store.edit().putString(key, value).commit())
            operation()
        } catch (error: Exception) {
            if (!store.edit().putString(key, previous).commit()) {
                Log.e("BedAlarms", "Falha ao recuperar o registro do alarme")
            }
            throw error
        }
    }

    fun schedule(alarm: BedAlarm) {
        update(alarm.id, alarm.data.toString()) { arm(alarm) }
    }

    fun arm(alarm: BedAlarm) {
        val info = AlarmManager.AlarmClockInfo(alarm.at, alarm.open(context))
        manager.setAlarmClock(info, operation(alarm.id))
    }

    fun cancel(id: Int) {
        update(id, null) { manager.cancel(operation(id)) }
        BedAlarmService.current?.refresh()
        context.getSystemService(NotificationManager::class.java).cancel(id)
    }
}

class RestoreBedAlarms : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            (Build.VERSION.SDK_INT < 31 ||
                action != AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED)
        ) return
        val manager = context.getSystemService(AlarmManager::class.java)
        if (Build.VERSION.SDK_INT >= 31 && !manager.canScheduleExactAlarms()) return
        val alarms = BedAlarms(context)
        for (alarm in alarms.all()) {
            try {
                alarms.arm(alarm)
            } catch (error: RuntimeException) {
                Log.w("BedAlarms", "Falha ao restaurar alarme", error)
            }
        }
    }
}
