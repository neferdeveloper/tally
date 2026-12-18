package com.neferdeveloper.gelirgidertakip

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var keypadChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val keypad = KeypadHaptics(this)
        keypadChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "gelir_gider/keypad_haptics"
        ).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "pulse") result.success(keypad.pulse())
                else result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        keypadChannel?.setMethodCallHandler(null)
        keypadChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
