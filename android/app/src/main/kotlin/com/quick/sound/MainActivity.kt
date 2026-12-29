package com.quick.sound

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val streams = mapOf(
        "call" to AudioManager.STREAM_VOICE_CALL,
        "media" to AudioManager.STREAM_MUSIC,
        "ring" to AudioManager.STREAM_RING,
        "notification" to AudioManager.STREAM_NOTIFICATION,
        "alarm" to AudioManager.STREAM_ALARM
    )

    private var channel: MethodChannel? = null

    private val volumeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            channel?.invokeMethod("changed", readAll(audio))
        }
    }

    override fun onStart() {
        super.onStart()
        val filter = IntentFilter().apply {
            addAction("android.media.VOLUME_CHANGED_ACTION")
            addAction(AudioManager.RINGER_MODE_CHANGED_ACTION)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(volumeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(volumeReceiver, filter)
        }
    }

    override fun onStop() {
        unregisterReceiver(volumeReceiver)
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager

        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "quick_volume/audio")
        channel!!.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAll" -> result.success(readAll(audio))
                    "set" -> {
                        val stream = streams[call.argument<String>("stream")]
                        val value = call.argument<Int>("value")
                        if (stream == null || value == null) {
                            result.error("BAD_ARGS", "Unknown stream or value", null)
                        } else {
                            try {
                                audio.setStreamVolume(stream, value, 0)
                                result.success(readAll(audio))
                            } catch (e: SecurityException) {
                                result.error("BLOCKED", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun readAll(audio: AudioManager) = streams.mapValues { (_, stream) ->
        mapOf(
            "current" to audio.getStreamVolume(stream),
            "min" to if (Build.VERSION.SDK_INT >= 28) audio.getStreamMinVolume(stream) else 0,
            "max" to audio.getStreamMaxVolume(stream)
        )
    }
}