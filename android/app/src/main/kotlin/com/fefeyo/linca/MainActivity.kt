package com.fefeyo.linca

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.fefeyo.linca/gallery")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requiresLegacyWrite" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.Q)
                    else -> result.notImplemented()
                }
            }
    }
}
