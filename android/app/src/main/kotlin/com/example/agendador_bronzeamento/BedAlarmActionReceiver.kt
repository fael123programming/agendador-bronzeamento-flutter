package com.example.agendador_bronzeamento

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import kotlin.math.roundToInt

class BedAlarmActionReceiver : BroadcastReceiver() {
    companion object {
        private const val CONFIRMATION_ID_BASE = 1_000_000
        private const val CONFIRMATION_TIMEOUT_MS = 8_000L
        private val lock = Any()
    }

    override fun onReceive(context: Context, intent: Intent) {
        val intentAction = intent.action ?: return
        if (intentAction != BedAlarm.ACTION_CONFIRM_ALARM &&
            intentAction != BedAlarm.ACTION_ADJUST_SHORTER &&
            intentAction != BedAlarm.ACTION_ADJUST_LONGER
        ) {
            return
        }
        val alarmId = intent.getIntExtra(BedAlarm.EXTRA_ALARM_ID, -1)
        val payload = intent.getStringExtra(BedAlarm.EXTRA_PAYLOAD)
        val action = intent.getStringExtra(BedAlarm.EXTRA_ACTION)
        if (alarmId <= 0 || payload.isNullOrBlank() || (action != "next" && action != "finish")) {
            return
        }
        val appContext = context.applicationContext
        val pendingResult = goAsync()
        Thread {
            try {
                when (intentAction) {
                    BedAlarm.ACTION_CONFIRM_ALARM ->
                        handleConfirm(appContext, alarmId, payload, action)
                    BedAlarm.ACTION_ADJUST_SHORTER ->
                        handleAdjustNext(appContext, alarmId, payload, direction = -1)
                    BedAlarm.ACTION_ADJUST_LONGER ->
                        handleAdjustNext(appContext, alarmId, payload, direction = 1)
                }
            } catch (error: Exception) {
                Log.w("BedAlarms", "Falha ao processar ação da notificação", error)
            } finally {
                pendingResult.finish()
            }
        }.start()
    }

    private fun parsePayload(
        alarmId: Int,
        payload: String,
    ): Triple<Int, Int, Long>? {
        val parts = payload.split('/')
        if (parts.size != 4 || parts[0] != "maca") return null
        val sessionId = parts[1].toIntOrNull() ?: return null
        val expectedTurn = parts[2].toIntOrNull() ?: return null
        val expectedDeadline = parts[3].toLongOrNull() ?: return null
        if (sessionId <= 0 ||
            expectedTurn !in 1..BedAlarm.MAX_TURNS ||
            alarmId.toLong() != sessionId * BedAlarm.MAX_TURNS.toLong() + expectedTurn
        ) {
            return null
        }
        val dueAtMillis = (expectedDeadline - 1) / 1000 + 1
        val isRinging = BedAlarmService.current?.ringing?.contains(alarmId) == true
        if (!isRinging && System.currentTimeMillis() < dueAtMillis) return null
        return Triple(sessionId, expectedTurn, expectedDeadline)
    }

    private fun handleAdjustNext(
        context: Context,
        alarmId: Int,
        payload: String,
        direction: Int,
    ) = synchronized(lock) {
        val (sessionId, expectedTurn, expectedDeadline) = parsePayload(alarmId, payload) ?: return
        val dbFile = context.getDatabasePath("base_de_dados.db")
        if (!dbFile.exists()) return

        val alarms = BedAlarms(context)
        val db = SQLiteDatabase.openDatabase(
            dbFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        )
        try {
            db.rawQuery("PRAGMA busy_timeout = 5000", null).close()
            db.execSQL("PRAGMA foreign_keys = ON")

            val hasSessionDurations = hasColumn(db, "ActiveSession", "turnDurations")
            if (!hasSessionDurations) return
            val row = loadSession(db, sessionId, expectedTurn, hasSessionDurations) ?: return
            if (row.deadline == null || row.deadline != expectedDeadline || row.turn >= row.turns) {
                return
            }

            val nextTurn = row.turn + 1
            val durations = parseDurations(row.turnDurations, row.turns, row.seconds).toMutableList()
            val currentNext = durations[nextTurn - 1]
            val nextKind = BedTurnFormatting.stageKind(nextTurn)
            val stagePresets = loadStagePresets(db, nextKind)
            val updatedNext = BedTurnFormatting.stepDuration(
                currentSeconds = currentNext,
                stagePresets = stagePresets,
                kind = nextKind,
                direction = direction,
            )
            if (updatedNext == currentNext) return
            durations[nextTurn - 1] = updatedNext

            db.beginTransaction()
            try {
                val values = ContentValues().apply {
                    put("turnDurations", durations.joinToString(","))
                }
                val updated = db.update(
                    "ActiveSession",
                    values,
                    "id = ? AND turn = ? AND turn < turns",
                    arrayOf(sessionId.toString(), expectedTurn.toString()),
                )
                if (updated != 1) return
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }

            val clientName = loadClientName(db, row.clientId)
            val dueAtMillis = (expectedDeadline - 1) / 1000 + 1
            val refreshed = BedTurnFormatting.buildAlarm(
                id = alarmId,
                at = dueAtMillis,
                payload = payload,
                bed = row.bed,
                turn = row.turn,
                turns = row.turns,
                clientName = clientName,
                nextSeconds = updatedNext,
                nextStagePresets = stagePresets,
            )
            alarms.updateInPlace(refreshed)
            val version = BedAlarmSync.bump(context)
            MainActivity.notifySessionsChanged(version)
        } finally {
            db.close()
        }
    }

    private fun handleConfirm(
        context: Context,
        alarmId: Int,
        payload: String,
        action: String,
    ) = synchronized(lock) {
        val (sessionId, expectedTurn, expectedDeadline) = parsePayload(alarmId, payload) ?: return
        val dbFile = context.getDatabasePath("base_de_dados.db")
        if (!dbFile.exists()) return

        val alarms = BedAlarms(context)
        val db = SQLiteDatabase.openDatabase(
            dbFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        )
        try {
            db.rawQuery("PRAGMA busy_timeout = 5000", null).close()
            db.execSQL("PRAGMA foreign_keys = ON")

            val hasSessionDurations = hasColumn(db, "ActiveSession", "turnDurations")
            val hasBronzeDurations = hasColumn(db, "Bronze", "turnDurations")
            val row = loadSession(db, sessionId, expectedTurn, hasSessionDurations) ?: return
            if (row.deadline == null || row.deadline != expectedDeadline) return
            val isLast = row.turn == row.turns
            if ((action == "finish" && !isLast) || (action == "next" && isLast)) return

            val durations = parseDurations(row.turnDurations, row.turns, row.seconds)
            val clientName = loadClientName(db, row.clientId)

            if (action == "finish") {
                db.beginTransaction()
                try {
                    val removed = db.delete(
                        "ActiveSession",
                        "id = ? AND turn = ? AND turn = turns",
                        arrayOf(sessionId.toString(), expectedTurn.toString()),
                    )
                    if (removed != 1) return
                    val avgSecs = (durations.sum().toDouble() / row.turns)
                        .roundToInt()
                        .coerceIn(1, 86399)
                    val bronzeValues = ContentValues().apply {
                        put("clientId", row.clientId)
                        put("totalSecs", avgSecs)
                        put("turnArounds", row.turns)
                        put("price", row.price)
                        // Mesmo formato de DateTime.toString() usado pelo Dart/sqflite.
                        put("timestamp", row.startedAt.replaceFirst('T', ' '))
                        if (hasBronzeDurations) {
                            put("turnDurations", durations.joinToString(","))
                        }
                    }
                    check(db.insertOrThrow("Bronze", null, bronzeValues) > 0)
                    db.execSQL(
                        "UPDATE Client SET bronzes = bronzes + 1 WHERE id = ?",
                        arrayOf(row.clientId),
                    )
                    db.setTransactionSuccessful()
                } finally {
                    db.endTransaction()
                }

                alarms.cancel(alarmId)
                val version = BedAlarmSync.bump(context)
                MainActivity.notifySessionsChanged(version)
                showConfirmation(
                    context = context,
                    bed = row.bed,
                    clientName = clientName,
                    body = "Bronze salvo no histórico.",
                )
            } else {
                val alarmManager = context.getSystemService(AlarmManager::class.java)
                if (Build.VERSION.SDK_INT >= 31 && !alarmManager.canScheduleExactAlarms()) {
                    Log.w("BedAlarms", "Permissão de alarme exato indisponível em segundo plano")
                    showConfirmation(
                        context = context,
                        bed = row.bed,
                        clientName = clientName,
                        body = "Permissão de alarmes exatos desativada. Abra o app para continuar.",
                    )
                    return
                }

                val nextTurn = row.turn + 1
                val nextSeconds = durations[nextTurn - 1]
                val nextAtMillis = System.currentTimeMillis() + nextSeconds * 1000L
                val nextDeadlineMicros = nextAtMillis * 1000L
                val nextAlarmId = sessionId * BedAlarm.MAX_TURNS + nextTurn
                val nextPayload = "maca/$sessionId/$nextTurn/$nextDeadlineMicros"
                val followingSeconds = if (nextTurn < row.turns) durations[nextTurn] else null
                val followingPresets = if (nextTurn < row.turns) {
                    loadStagePresets(db, BedTurnFormatting.stageKind(nextTurn + 1))
                } else {
                    null
                }
                val nextAlarm = BedTurnFormatting.buildAlarm(
                    id = nextAlarmId,
                    at = nextAtMillis,
                    payload = nextPayload,
                    bed = row.bed,
                    turn = nextTurn,
                    turns = row.turns,
                    clientName = clientName,
                    nextSeconds = followingSeconds,
                    nextStagePresets = followingPresets,
                )

                var committed = false
                var scheduledNextId: Int? = null
                try {
                    db.beginTransaction()
                    try {
                        val updateValues = ContentValues().apply {
                            put("turn", nextTurn)
                            put("seconds", nextSeconds)
                            put("deadline", nextDeadlineMicros)
                            if (hasSessionDurations) {
                                put("turnDurations", durations.joinToString(","))
                            }
                        }
                        val updated = db.update(
                            "ActiveSession",
                            updateValues,
                            "id = ? AND turn = ? AND turn < turns",
                            arrayOf(sessionId.toString(), expectedTurn.toString()),
                        )
                        if (updated != 1) return
                        alarms.schedule(nextAlarm)
                        scheduledNextId = nextAlarm.id
                        db.setTransactionSuccessful()
                    } finally {
                        db.endTransaction()
                    }
                    committed = true
                } catch (error: Exception) {
                    if (!committed && scheduledNextId != null) {
                        runCatching { alarms.cancel(scheduledNextId) }
                    }
                    throw error
                }

                alarms.cancel(alarmId)
                val version = BedAlarmSync.bump(context)
                MainActivity.notifySessionsChanged(version)

                val step = BedTurnFormatting.stepLabel(nextTurn)
                val clockText = BedTurnFormatting.formatClock24h(nextAtMillis)
                val durationText = BedTurnFormatting.formatDuration(nextSeconds)
                val confirmBody = if (step != null) {
                    "Virada $nextTurn/${row.turns} iniciada — $step ($durationText • alerta às $clockText)"
                } else {
                    "Virada $nextTurn/${row.turns} iniciada ($durationText • alerta às $clockText)"
                }
                showConfirmation(
                    context = context,
                    bed = row.bed,
                    clientName = clientName,
                    body = confirmBody,
                )
            }
        } finally {
            db.close()
        }
    }

    private data class SessionRow(
        val bed: Int,
        val clientId: Int,
        val seconds: Int,
        val turns: Int,
        val turn: Int,
        val price: String,
        val startedAt: String,
        val deadline: Long?,
        val turnDurations: String?,
    )

    private fun hasColumn(db: SQLiteDatabase, table: String, column: String): Boolean {
        db.rawQuery("PRAGMA table_info($table)", null).use { cursor ->
            val nameIdx = cursor.getColumnIndex("name")
            while (cursor.moveToNext()) {
                if (nameIdx >= 0 && cursor.getString(nameIdx) == column) return true
            }
        }
        return false
    }

    private fun parseDurations(raw: String?, turns: Int, fallback: Int): List<Int> {
        val parts = raw?.trim()?.takeIf { it.isNotEmpty() }?.split(',')
        if (parts != null && parts.size == turns) {
            val parsed = parts.mapNotNull { it.trim().toIntOrNull()?.takeIf { n -> n in 1..86399 } }
            if (parsed.size == turns) return parsed
        }
        return List(turns) { fallback }
    }

    private fun loadStagePresets(db: SQLiteDatabase, kind: String): List<Int> {
        val hasPresetTable = db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'TurnPreset'",
            null,
        ).use { it.moveToFirst() }
        if (!hasPresetTable) return BedTurnFormatting.defaultPresets(kind)

        val hasKind = hasColumn(db, "TurnPreset", "kind")
        val query = if (hasKind) {
            "SELECT seconds FROM TurnPreset WHERE kind = ? ORDER BY seconds ASC"
        } else {
            "SELECT seconds FROM TurnPreset ORDER BY seconds ASC"
        }
        val args = if (hasKind) arrayOf(kind) else null
        val items = mutableListOf<Int>()
        db.rawQuery(query, args).use { cursor ->
            while (cursor.moveToNext()) {
                val secs = cursor.getInt(0)
                if (secs in 1..86399) items.add(secs)
            }
        }
        return if (items.isEmpty()) BedTurnFormatting.defaultPresets(kind) else items
    }

    private fun loadSession(
        db: SQLiteDatabase,
        sessionId: Int,
        expectedTurn: Int,
        hasDurations: Boolean,
    ): SessionRow? {
        val columns = if (hasDurations) {
            "bed, clientId, seconds, turns, turn, price, startedAt, deadline, turnDurations"
        } else {
            "bed, clientId, seconds, turns, turn, price, startedAt, deadline, NULL"
        }
        db.rawQuery(
            """
            SELECT $columns
            FROM ActiveSession
            WHERE id = ? AND turn = ?
            """.trimIndent(),
            arrayOf(sessionId.toString(), expectedTurn.toString()),
        ).use { cursor ->
            if (!cursor.moveToFirst()) return null
            return SessionRow(
                bed = cursor.getInt(0),
                clientId = cursor.getInt(1),
                seconds = cursor.getInt(2),
                turns = cursor.getInt(3),
                turn = cursor.getInt(4),
                price = cursor.getString(5),
                startedAt = cursor.getString(6),
                deadline = if (cursor.isNull(7)) null else cursor.getLong(7),
                turnDurations = if (cursor.isNull(8)) null else cursor.getString(8),
            )
        }
    }

    private fun loadClientName(db: SQLiteDatabase, clientId: Int): String? {
        db.rawQuery(
            "SELECT name FROM Client WHERE id = ?",
            arrayOf(clientId.toString()),
        ).use { cursor ->
            return if (cursor.moveToFirst() && !cursor.isNull(0)) {
                cursor.getString(0)?.trim()?.takeIf { it.isNotEmpty() }
            } else {
                null
            }
        }
    }

    private fun showConfirmation(
        context: Context,
        bed: Int,
        clientName: String?,
        body: String,
    ) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val title = if (clientName != null) "Maca $bed • $clientName" else "Maca $bed"
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            CONFIRMATION_ID_BASE + bed,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = NotificationCompat.Builder(context, BedAlarmService.CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_wb_sunny)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(contentIntent)
            .setOngoing(false)
            .setAutoCancel(true)
            .setSilent(true)
            .setTimeoutAfter(CONFIRMATION_TIMEOUT_MS)
            .build()
        manager.notify(CONFIRMATION_ID_BASE + bed, notification)
    }
}
