package com.learning.hydrosense

import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

object HydroSenseEngine {
    const val ENGINE_ID = "hydrosense_engine"
    private const val CHANNEL = "com.learning.hydrosense/foreground"

    fun getOrCreate(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ENGINE_ID)?.let { return it }

        val appContext = context.applicationContext
        val engine = FlutterEngine(appContext)
        registerChannel(appContext, engine)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint.createDefault()
        )
        cache.put(ENGINE_ID, engine)
        return engine
    }

    private fun registerChannel(appContext: Context, engine: FlutterEngine) {
        MethodChannel(
            engine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start", "update" -> {
                    val status = call.argument<String>("status")
                    val intent = Intent(appContext, HydroSenseForegroundService::class.java).apply {
                        if (status != null) {
                            putExtra(HydroSenseForegroundService.EXTRA_STATUS, status)
                        }
                    }
                    ContextCompat.startForegroundService(appContext, intent)
                    result.success(true)
                }

                "stop" -> {
                    appContext.stopService(
                        Intent(appContext, HydroSenseForegroundService::class.java)
                    )
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }
}
