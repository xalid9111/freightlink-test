package app.tirlink

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/** Shows what push-send sends — also while the app is closed (as web/push_sw.js). */
class PushService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val d = message.data
        if (!getSharedPreferences(PushChannel.PREFS, Context.MODE_PRIVATE).getBoolean(PushChannel.ON, false)) return
        val shade = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val title = d["title"].orEmpty().ifEmpty { "TırLink" }
        val tag = d["tag"].orEmpty().ifEmpty { "tirlink" }

        // The same chat again: one notification with a count instead of many.
        val old = shade.activeNotifications.firstOrNull { it.tag == tag }
        val count = (old?.notification?.extras?.getInt(COUNT, 1) ?: 0) + 1
        val body = d["body"].orEmpty() + if (count > 1) " (+${count - 1})" else ""

        val open = Intent(this, MainActivity::class.java)
            .setAction("app.tirlink.OPEN.$tag") // one pending intent per chat
            .putExtra(PushChannel.URL, d["url"])
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        val b = if (Build.VERSION.SDK_INT >= 26) {
            shade.createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.push_channel), NotificationManager.IMPORTANCE_HIGH),
            )
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
        }
        b.setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setNumber(count)
            .extras.putInt(COUNT, count)
        shade.notify(tag, 1, b.build())
    }

    private companion object {
        const val CHANNEL = "tirlink"
        const val COUNT = "tirlink_count"
    }
}
