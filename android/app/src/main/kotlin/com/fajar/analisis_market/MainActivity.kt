package com.fajar.analisis_market

import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "ewf/device"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // ID perangkat yang stabil antar reinstall. Dipakai untuk
                    // menahan masa uji di server, bukan untuk identitas pribadi.
                    "androidId" -> {
                        val id = try {
                            Settings.Secure.getString(
                                contentResolver,
                                Settings.Secure.ANDROID_ID
                            )
                        } catch (e: Exception) {
                            null
                        }
                        result.success(id)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
