package com.neferdeveloper.gelirgidertakip

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * Ödeme hatırlatmaları. Liste cihazda saklanır ki yeniden başlatma veya
 * güncelleme sonrasında alarmlar tekrar kurulabilsin.
 */
internal object Reminders {
    private const val PREFS = "tally_reminders"
    private const val KEY = "items"
    private const val CHANNEL = "payments"
    private const val ACTION = "tally.REMIND"

    fun replace(context: Context, items: List<Map<*, *>>) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        stored(context).forEach { alarms.cancel(alarmIntent(context, it.getInt("id"))) }

        val array = JSONArray()
        items.forEachIndexed { index, item ->
            array.put(
                JSONObject()
                    .put("id", index)
                    .put("title", item["title"] as String)
                    .put("body", item["body"] as String)
                    .put("at", (item["at"] as Number).toLong())
            )
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY, array.toString()).apply()
        schedule(context)
    }

    fun schedule(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        stored(context).filter { it.getLong("at") > now }.forEach {
            // Dakikası önemli değil; kesin alarm izni istemiyoruz.
            alarms.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, it.getLong("at"), alarmIntent(context, it.getInt("id"))
            )
        }
    }

    @Suppress("DEPRECATION")
    fun show(context: Context, id: Int) {
        val item = stored(context).firstOrNull { it.getInt("id") == id } ?: return
        val manager = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL, "Ödeme hatırlatmaları", NotificationManager.IMPORTANCE_DEFAULT
                )
            )
            Notification.Builder(context, CHANNEL)
        } else {
            Notification.Builder(context)
        }
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
        builder
            .setSmallIcon(R.drawable.ic_reminder)
            .setContentTitle(item.getString("title"))
            .setContentText(item.getString("body"))
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
        if (open != null) {
            builder.setContentIntent(
                PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE)
            )
        }
        manager.notify(id, builder.build())
    }

    fun isReminder(intent: Intent) = intent.action == ACTION

    private fun alarmIntent(context: Context, id: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            id,
            Intent(context, ReminderReceiver::class.java).setAction(ACTION).putExtra("id", id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun stored(context: Context): List<JSONObject> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY, null) ?: return emptyList()
        val array = JSONArray(raw)
        return List(array.length()) { array.getJSONObject(it) }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (Reminders.isReminder(intent)) {
            Reminders.show(context, intent.getIntExtra("id", -1))
        } else {
            // Telefon yeniden başladı veya uygulama güncellendi.
            Reminders.schedule(context)
        }
    }
}
