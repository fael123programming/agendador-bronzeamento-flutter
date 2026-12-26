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
import org.json.JSONObject

class BedAlarmActionReceiver : BroadcastReceiver() {
    companion object {
        private const val CONFIRMATION_ID_BASE = 1_000_000
        private const val CONFIRMATION_TIMEOUT_MS = 8_000L
        private val lock = Any()
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != BedAlarm.ACTION_CONFIRM_ALARM) return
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
                handleConfirm(appContext, alarmId, payload, action)
            } catch (error: Exception) {
                Log.w("BedAlarms", "Falha ao confirmar virada pela notificação", error)
            } finally {
                pendingResult.finish()
            }
        }.start()
    }

    private fun handleConfirm(
        context: Context,
        alarmId: Int,
        payload: String,
        action: String,
    ) = synchronized(lock) {
        val parts = payload.split('/')
        if (parts.size != 4 || parts[0] != "maca") return
        val sessionId = parts[1].toIntOrNull() ?: return
        val expectedTurn = parts[2].toIntOrNull() ?: return
        val expectedDeadline = parts[3].toLongOrNull() ?: return
        if (sessionId <= 0 ||
            expectedTurn !in 1..BedAlarm.MAX_TURNS ||
            alarmId.toLong() != sessionId * BedAlarm.MAX_TURNS.toLong() + expectedTurn
        ) {
            return
        }
        val dueAtMillis = (expectedDeadline - 1) / 1000 + 1
        val isRinging = BedAlarmService.current?.ringing?.contains(alarmId) == true
        if (!isRinging && System.currentTimeMillis() < dueAtMillis) return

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

            val row = loadSession(db, sessionId, expectedTurn) ?: return
            if (row.deadline == null || row.deadline != expectedDeadline) return
            val isLast = row.turn == row.turns
            if ((action == "finish" && !isLast) || (action == "next" && isLast)) return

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
                    val bronzeValues = ContentValues().apply {
                        put("clientId", row.clientId)
                        put("totalSecs", row.seconds)
                        put("turnArounds", row.turns)
                        put("price", row.price)
                        // Mesmo formato de DateTime.toString() usado pelo Dart/sqflite.
                        put("timestamp", row.startedAt.replaceFirst('T', ' '))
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
                val nextAtMillis = System.currentTimeMillis() + row.seconds * 1000L
                val nextDeadlineMicros = nextAtMillis * 1000L
                val nextAlarmId = sessionId * BedAlarm.MAX_TURNS + nextTurn
                val nextPayload = "maca/$sessionId/$nextTurn/$nextDeadlineMicros"
                val nextIsLast = nextTurn == row.turns
                val nextAction = if (nextIsLast) "finish" else "next"
                val nextLabel = if (nextIsLast) "Salvar bronze" else "Próxima virada"
                val (nextTitle, nextBody) = BedTurnFormatting.formatAlert(
                    bed = row.bed,
                    turn = nextTurn,
                    turns = row.turns,
                    clientName = clientName,
                )
                val nextAlarm = BedAlarm(
                    JSONObject(
                        mapOf(
                            "id" to nextAlarmId,
                            "at" to nextAtMillis,
                            "payload" to nextPayload,
                            "title" to nextTitle,
                            "body" to nextBody,
                            "action" to nextAction,
                            "label" to nextLabel,
                        ),
                    ),
                )

                var committed = false
                var scheduledNextId: Int? = null
                try {
                    db.beginTransaction()
                    try {
                        val updateValues = ContentValues().apply {
                            put("turn", nextTurn)
                            put("deadline", nextDeadlineMicros)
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
                val confirmBody = if (step != null) {
                    "Virada $nextTurn/${row.turns} iniciada — $step (alerta às $clockText)"
                } else {
                    "Virada $nextTurn/${row.turns} iniciada (alerta às $clockText)"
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
    )

    private fun loadSession(
        db: SQLiteDatabase,
        sessionId: Int,
        expectedTurn: Int,
    ): SessionRow? {
        db.rawQuery(
            """
            SELECT bed, clientId, seconds, turns, turn, price, startedAt, deadline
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
