package com.neferdeveloper.gelirgidertakip

import android.Manifest
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var keypadChannel: MethodChannel? = null
    private var reminderChannel: MethodChannel? = null
    private var pendingPermission: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val keypad = KeypadHaptics(this)
        keypadChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "tally/keypad_haptics"
        ).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "pulse") result.success(keypad.pulse())
                else result.notImplemented()
            }
        }
        reminderChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "tally/reminders"
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "replace" -> {
                        val items = (call.arguments as? List<*>)?.filterIsInstance<Map<*, *>>()
                        Reminders.replace(applicationContext, items.orEmpty())
                        result.success(null)
                    }
                    "requestPermission" -> requestNotifications(result)
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            pendingPermission?.success(false)
            pendingPermission = result
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
            return
        }
        result.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_NOTIFICATIONS) return
        pendingPermission?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        )
        pendingPermission = null
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        keypadChannel?.setMethodCallHandler(null)
        keypadChannel = null
        reminderChannel?.setMethodCallHandler(null)
        reminderChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private companion object {
        const val REQUEST_NOTIFICATIONS = 4711
    }
}
