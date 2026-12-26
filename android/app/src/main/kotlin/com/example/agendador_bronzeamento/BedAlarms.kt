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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object BedAlarmSync {
    private const val PREFS = "bed_alarm_prefs"
    private const val KEY_SYNC_VERSION = "sessions_sync_version"

    @Synchronized
    fun current(context: Context): Int =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getInt(KEY_SYNC_VERSION, 0)

    @Synchronized
    fun bump(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val next = prefs.getInt(KEY_SYNC_VERSION, 0) + 1
        prefs.edit().putInt(KEY_SYNC_VERSION, next).commit()
        return next
    }
}

object BedTurnFormatting {
    private val steps = listOf(
        "Maca • Lado direito",
        "Maca • Lado esquerdo",
        "Cadeira (sentada) • Lado direito",
        "Cadeira (sentada) • Lado esquerdo",
        "Maca (de bruços) • Lado direito",
        "Maca (de bruços) • Lado esquerdo",
    )

    fun stepLabel(turn: Int): String? = steps.getOrNull(turn - 1)

    fun stageKind(turn: Int): String = if (turn == 3 || turn == 4) "cadeira" else "maca"

    fun defaultPresets(kind: String): List<Int> =
        if (kind == "cadeira") listOf(600, 720) else listOf(900, 1200, 1500)

    fun formatDuration(seconds: Int): String {
        val hours = seconds / 3600
        val mins = (seconds % 3600) / 60
        val secs = seconds % 60
        val parts = buildList {
            if (hours > 0) add("${hours}h")
            if (mins > 0) add("$mins min")
            if (secs > 0) add("$secs s")
        }
        return if (parts.isEmpty()) "0 s" else parts.joinToString(" ")
    }

    fun formatCompactDuration(seconds: Int): String {
        val hours = seconds / 3600
        val mins = (seconds % 3600) / 60
        val secs = seconds % 60
        return when {
            hours > 0 && mins == 0 && secs == 0 -> "${hours}h"
            hours > 0 && secs == 0 -> "${hours}h${mins.toString().padLeftZero()}"
            hours == 0 && mins > 0 && secs == 0 -> "${mins}m"
            hours == 0 && mins > 0 -> "${mins}m${secs.toString().padLeftZero()}s"
            hours == 0 && mins == 0 -> "${secs}s"
            else -> "${hours}h${mins}m${secs}s"
        }
    }

    private fun String.padLeftZero(): String = if (length < 2) "0$this" else this

    fun stepDuration(
        currentSeconds: Int,
        stagePresets: List<Int>,
        kind: String,
        direction: Int,
    ): Int {
        val sorted = stagePresets.filter { it in 1..86399 }.distinct().sorted()
        val fallback = if (kind == "cadeira") 120 else 300
        if (direction > 0) {
            for (value in sorted) {
                if (value > currentSeconds) return value
            }
            return (currentSeconds + fallback).coerceIn(1, 86399)
        }
        for (value in sorted.asReversed()) {
            if (value < currentSeconds) return value
        }
        if (currentSeconds > 60) {
            return (currentSeconds - fallback).coerceIn(60, 86399)
        }
        return (currentSeconds - 10).coerceIn(1, 86399)
    }

    fun formatAlert(
        bed: Int,
        turn: Int,
        turns: Int,
        clientName: String?,
        nextSeconds: Int? = null,
    ): Pair<String, String> {
        val cleanName = clientName?.trim()?.takeIf { it.isNotEmpty() }
        val isLast = turn == turns
        val status = if (isLast) "Fim do bronze" else "Hora de virar"
        val title = if (cleanName != null) {
            "Maca $bed • $cleanName"
        } else {
            "Maca $bed • $status"
        }
        val next = if (isLast) null else stepLabel(turn + 1)
        val durationSuffix = if (!isLast && nextSeconds != null) {
            " (${formatDuration(nextSeconds)})"
        } else {
            ""
        }
        val body = when {
            isLast -> if (cleanName != null) {
                "Fim do bronze ($turn/$turns) — Todas as viradas concluídas."
            } else {
                "Virada $turn de $turns concluída."
            }
            next != null -> if (cleanName != null) {
                "Hora de virar ($turn/$turns) — Próxima: $next$durationSuffix"
            } else {
                "Virada $turn de $turns concluída — Próxima: $next$durationSuffix"
            }
            else -> if (cleanName != null) {
                "Hora de virar ($turn/$turns)."
            } else {
                "Virada $turn de $turns concluída."
            }
        }
        return title to body
    }

    fun buildAlarm(
        id: Int,
        at: Long,
        payload: String,
        bed: Int,
        turn: Int,
        turns: Int,
        clientName: String?,
        nextSeconds: Int?,
        nextStagePresets: List<Int>?,
    ): BedAlarm {
        val isLast = turn == turns
        val action = if (isLast) "finish" else "next"
        val (title, body) = formatAlert(bed, turn, turns, clientName, nextSeconds)
        val map = mutableMapOf<String, Any?>(
            "id" to id,
            "at" to at,
            "payload" to payload,
            "title" to title,
            "body" to body,
            "action" to action,
            "label" to if (isLast) {
                "Salvar bronze"
            } else if (nextSeconds != null) {
                "Iniciar ${formatCompactDuration(nextSeconds)}"
            } else {
                "Próxima virada"
            },
        )
        if (!isLast && nextSeconds != null) {
            val nextKind = stageKind(turn + 1)
            val presets = nextStagePresets ?: defaultPresets(nextKind)
            val shorter = stepDuration(nextSeconds, presets, nextKind, -1)
            val longer = stepDuration(nextSeconds, presets, nextKind, 1)
            map["nextSeconds"] = nextSeconds
            if (shorter < nextSeconds) {
                map["shorterSeconds"] = shorter
                map["shorterLabel"] = "− ${formatCompactDuration(shorter)}"
            }
            if (longer > nextSeconds) {
                map["longerSeconds"] = longer
                map["longerLabel"] = "+ ${formatCompactDuration(longer)}"
            }
        }
        return BedAlarm(JSONObject(map))
    }

    fun formatClock24h(millis: Long): String =
        SimpleDateFormat("HH:mm", Locale("pt", "BR")).format(Date(millis))
}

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

    fun defaultCandidates(context: Context): List<Uri> = listOf(
        defaultAlarmUri(context),
        Settings.System.DEFAULT_ALARM_ALERT_URI,
        Settings.System.DEFAULT_NOTIFICATION_URI,
    ).distinct()

    fun candidates(context: Context): List<Uri> = listOfNotNull(
        savedUri(context),
        defaultAlarmUri(context),
        Settings.System.DEFAULT_ALARM_ALERT_URI,
        Settings.System.DEFAULT_NOTIFICATION_URI,
    ).distinct()

    fun previewCandidates(
        context: Context,
        uriArg: String?,
        useSaved: Boolean,
    ): List<Uri> = when {
        useSaved -> candidates(context)
        !uriArg.isNullOrBlank() -> listOf(Uri.parse(uriArg))
        else -> defaultCandidates(context)
    }

    fun titleFor(context: Context, uri: Uri): String? =
        try {
            RingtoneManager.getRingtone(context, uri)
                ?.getTitle(context)
                ?.trim()
                ?.takeIf { it.isNotEmpty() }
        } catch (_: Exception) {
            null
        }

    fun describe(context: Context): Map<String, Any?> {
        val saved = savedUri(context)
        val uri = saved ?: defaultAlarmUri(context)
        return mapOf(
            "custom" to (saved != null),
            "title" to titleFor(context, uri),
            "uri" to saved?.toString(),
        )
    }

    fun list(context: Context): Map<String, Any?> {
        val saved = savedUri(context)?.toString()
        val defaultTitle = titleFor(context, defaultAlarmUri(context))
        val items = mutableListOf<Map<String, Any?>>()
        val seen = linkedSetOf<String>()

        fun collect(type: Int, category: String) {
            try {
                val manager = RingtoneManager(context).apply { setType(type) }
                val cursor = manager.cursor ?: return
                cursor.use {
                    val count = it.count
                    for (position in 0 until count) {
                        if (!it.moveToPosition(position)) continue
                        val uri = try {
                            manager.getRingtoneUri(position)
                        } catch (_: Exception) {
                            null
                        } ?: continue
                        val key = uri.toString()
                        if (key.isBlank() || !seen.add(key)) continue
                        val title = it.getString(RingtoneManager.TITLE_COLUMN_INDEX)
                            ?.trim()
                            ?.takeIf { text -> text.isNotEmpty() }
                            ?: titleFor(context, uri)
                            ?: continue
                        items.add(
                            mapOf(
                                "uri" to key,
                                "title" to title,
                                "category" to category,
                            ),
                        )
                    }
                }
            } catch (error: Exception) {
                Log.w("BedAlarms", "Falha ao listar toques ($category)", error)
            }
        }

        collect(RingtoneManager.TYPE_ALARM, "alarm")
        collect(RingtoneManager.TYPE_NOTIFICATION, "notification")

        if (saved != null && seen.add(saved)) {
            val savedTitle = titleFor(context, Uri.parse(saved)) ?: "Toque personalizado"
            items.add(
                mapOf(
                    "uri" to saved,
                    "title" to savedTitle,
                    "category" to "alarm",
                ),
            )
        }

        items.sortWith(
            compareBy<Map<String, Any?>> { if (it["category"] == "alarm") 0 else 1 }
                .thenBy { (it["title"] as String).lowercase() },
        )

        return mapOf(
            "selectedUri" to saved,
            "defaultTitle" to defaultTitle,
            "items" to items,
        )
    }
}

// Campos do alerta exibidos na tela bloqueada. O histórico completo fica no SQLite.
class BedAlarm(val data: JSONObject) {
    val id = data.get("id") as Int
    val at = data.get("at").toString().toLong()
    val payload = data.get("payload") as String
    val title = data.get("title") as String
    val body = data.get("body") as String
    val action = data.get("action") as String
    val label = data.get("label") as String
    val nextSeconds: Int? = data.optInt("nextSeconds", 0).takeIf { it in 1..86399 }
    val shorterSeconds: Int? = data.optInt("shorterSeconds", 0).takeIf { it in 1..86399 }
    val longerSeconds: Int? = data.optInt("longerSeconds", 0).takeIf { it in 1..86399 }
    val shorterLabel: String? = data.optString("shorterLabel", "").trim().takeIf { it.isNotEmpty() }
    val longerLabel: String? = data.optString("longerLabel", "").trim().takeIf { it.isNotEmpty() }

    init {
        // Mesmo contrato de Session.alarmId e Session.payload. Um registro
        // incoerente não produziria uma ação que o controlador pudesse aceitar.
        val parts = payload.split('/')
        require(parts.size == 4 && parts[0] == "maca")
        val session = parts[1].toInt()
        val turn = parts[2].toInt()
        val deadline = parts[3].toLong()
        require(
            session > 0 &&
                turn in 1..MAX_TURNS &&
                id.toLong() == session * MAX_TURNS.toLong() + turn,
        )
        require(deadline > 0 && at == (deadline - 1) / 1000 + 1)
        require(action == "finish" || (action == "next" && turn < MAX_TURNS))
        require(title.isNotBlank() && body.isNotBlank() && label.isNotBlank())
    }

    companion object {
        const val MAX_TURNS = 6
        const val ACTION_CONFIRM_ALARM = "com.example.agendador_bronzeamento.CONFIRM_ALARM"
        const val ACTION_ADJUST_SHORTER = "com.example.agendador_bronzeamento.ADJUST_NEXT_SHORTER"
        const val ACTION_ADJUST_LONGER = "com.example.agendador_bronzeamento.ADJUST_NEXT_LONGER"
        const val EXTRA_ALARM_ID = "alarmId"
        const val EXTRA_PAYLOAD = "payload"
        const val EXTRA_ACTION = "actionId"

        fun from(map: Map<*, *>) = BedAlarm(JSONObject(map))
    }

    // O plugin flutter_local_notifications entrega estes intents ao mesmo
    // callback em primeiro plano ou na abertura a frio.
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

    // Avança a virada ou salva o bronze direto pela barra de notificações,
    // sem exigir desbloqueio de tela nem abrir a Activity principal.
    fun confirmInBackground(context: Context): PendingIntent {
        val intent = Intent(context, BedAlarmActionReceiver::class.java).apply {
            action = ACTION_CONFIRM_ALARM
            putExtra(EXTRA_ALARM_ID, id)
            putExtra(EXTRA_PAYLOAD, payload)
            putExtra(EXTRA_ACTION, this@BedAlarm.action)
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    // Ajusta o tempo da próxima virada direto pela notificação sem desbloquear.
    fun adjustNextInBackground(context: Context, longer: Boolean): PendingIntent {
        val intent = Intent(context, BedAlarmActionReceiver::class.java).apply {
            action = if (longer) ACTION_ADJUST_LONGER else ACTION_ADJUST_SHORTER
            putExtra(EXTRA_ALARM_ID, id)
            putExtra(EXTRA_PAYLOAD, payload)
            putExtra(EXTRA_ACTION, this@BedAlarm.action)
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}

class BedAlarms(private val context: Context) {
    private val manager = context.getSystemService(AlarmManager::class.java)
    private val store = context.getSharedPreferences("bed_alarms", Context.MODE_PRIVATE)

    private fun migrateLegacyV2Alarm(key: String, raw: String): BedAlarm? {
        return try {
            val data = JSONObject(raw)
            val legacyId = data.get("id") as Int
            val payload = data.get("payload") as String
            val parts = payload.split('/')
            if (parts.size != 4 || parts[0] != "maca" || key != legacyId.toString()) {
                return null
            }
            val session = parts[1].toInt()
            val turn = parts[2].toInt()
            if (session <= 0 || turn !in 1..4 || legacyId.toLong() != session * 4L + turn) {
                return null
            }
            val newId = session * BedAlarm.MAX_TURNS + turn
            val migratedJson = JSONObject(raw).put("id", newId)
            val migrated = BedAlarm(migratedJson)
            val editor = store.edit().remove(key)
            val newKey = newId.toString()
            if (!store.contains(newKey)) {
                editor.putString(newKey, migrated.data.toString())
            }
            if (editor.commit()) {
                manager.cancel(operation(legacyId))
                context.getSystemService(NotificationManager::class.java).cancel(legacyId)
                Log.i("BedAlarms", "Alarme legado migrado ($legacyId -> $newId)")
            }
            if (store.getString(newKey, null) == migrated.data.toString()) migrated else null
        } catch (_: Exception) {
            null
        }
    }

    fun all(): List<BedAlarm> {
        val snapshot = store.all.toMap()
        val result = linkedMapOf<Int, BedAlarm>()
        for ((key, value) in snapshot) {
            val raw = value as? String
            if (raw == null) {
                Log.w("BedAlarms", "Registro de alarme inválido")
                continue
            }
            val parsed = try {
                val alarm = BedAlarm(JSONObject(raw))
                require(key == alarm.id.toString())
                alarm
            } catch (_: Exception) {
                migrateLegacyV2Alarm(key, raw) ?: run {
                    Log.w("BedAlarms", "Registro de alarme inválido")
                    null
                }
            }
            if (parsed != null) {
                result.putIfAbsent(parsed.id, parsed)
            }
        }
        return result.values.toList()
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
        val service = BedAlarmService.current
        if (alarm.at <= System.currentTimeMillis() &&
            service?.ringing?.contains(alarm.id) == true
        ) {
            updateInPlace(alarm)
            return
        }
        update(alarm.id, alarm.data.toString()) { arm(alarm) }
        service?.refreshOnMain()
    }

    fun updateInPlace(alarm: BedAlarm) {
        val key = alarm.id.toString()
        if (!store.contains(key)) return
        check(store.edit().putString(key, alarm.data.toString()).commit())
        val service = BedAlarmService.current
        if (service != null) {
            service.refreshOnMain()
        } else {
            val manager = context.getSystemService(NotificationManager::class.java)
            if (manager.areNotificationsEnabled()) {
                manager.notify(
                    alarm.id,
                    BedAlarmService.buildNotification(context, alarm, silent = true),
                )
            }
        }
    }

    fun arm(alarm: BedAlarm) {
        val info = AlarmManager.AlarmClockInfo(alarm.at, alarm.open(context))
        manager.setAlarmClock(info, operation(alarm.id))
    }

    fun cancel(id: Int) {
        update(id, null) { manager.cancel(operation(id)) }
        val service = BedAlarmService.current
        if (service != null) {
            service.refreshOnMain {
                context.getSystemService(NotificationManager::class.java).cancel(id)
            }
        } else {
            context.getSystemService(NotificationManager::class.java).cancel(id)
        }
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
