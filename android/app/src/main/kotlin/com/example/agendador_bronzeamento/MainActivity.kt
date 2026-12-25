package com.example.agendador_bronzeamento

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val alarms = BedAlarms(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fabi_bronze/alarms")
            .setMethodCallHandler { call, result ->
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
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("alarm", error.message, null)
                }
            }
    }
}
