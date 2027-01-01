package app.tirlink

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Notifications of the Android app (owner, 01.01.2027): what web/push.js does
 * on the site, for lib/core/notify/web_push_stub.dart. Nothing is asked and no
 * device code is made before the user taps "Bildirişləri aktiv et".
 */
class PushChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "app.tirlink/push")
    private val prefs = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private val shade = activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private var waiting: MethodChannel.Result? = null
    private var dartReady = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> result.success(state())
                "enable" -> enable(result)
                "current" -> if (state() == "granted" && prefs.getBoolean(ON, false)) token(result) else result.success(null)
                "disable" -> disable(result)
                "clear" -> {
                    clear(call.arguments as? String ?: "")
                    result.success(null)
                }
                // The notification that started the app; later ones come as "open".
                "opened" -> {
                    dartReady = true
                    result.success(takeUrl(activity.intent))
                }
                else -> result.notImplemented()
            }
        }
    }

    /** The same words as the browser's: granted / default / denied. */
    private fun state(): String {
        if (FirebaseApp.getApps(activity).isEmpty()) return "not_ready"
        if (Build.VERSION.SDK_INT < 33) return if (shade.areNotificationsEnabled()) "granted" else "denied"
        if (activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            return if (shade.areNotificationsEnabled()) "granted" else "denied"
        }
        // After two refusals Android shows no window any more: only the phone's settings.
        val canAsk = !prefs.getBoolean(ASKED, false) ||
            activity.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)
        return if (canAsk) "default" else "denied"
    }

    private fun enable(result: MethodChannel.Result) {
        when (state()) {
            "granted" -> turnOn(result)
            "default" -> {
                waiting?.success(mapOf("status" to "default"))
                waiting = result
                activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK)
            }
            else -> result.success(mapOf("status" to state()))
        }
    }

    /** The user answered the phone's permission window. */
    fun answered() {
        val result = waiting ?: return
        waiting = null
        // A window closed without an answer is a "no" Android does not count.
        prefs.edit().putBoolean(ASKED, true).apply()
        if (state() == "granted") turnOn(result) else result.success(mapOf("status" to "denied"))
    }

    private fun turnOn(result: MethodChannel.Result) {
        FirebaseMessaging.getInstance().token.addOnCompleteListener { t ->
            if (t.isSuccessful) {
                prefs.edit().putBoolean(ON, true).apply()
                result.success(mapOf("status" to "granted", "token" to t.result))
            } else {
                result.success(mapOf("status" to "error", "error" to (t.exception?.message ?: "")))
            }
        }
    }

    private fun token(result: MethodChannel.Result) {
        FirebaseMessaging.getInstance().token.addOnCompleteListener { t -> result.success(if (t.isSuccessful) t.result else null) }
    }

    /** "Söndür" / signing out: nothing is shown here any more, even if the server still sends. */
    private fun disable(result: MethodChannel.Result) {
        val was = prefs.getBoolean(ON, false)
        prefs.edit().putBoolean(ON, false).apply()
        clear("")
        if (!was || FirebaseApp.getApps(activity).isEmpty()) return result.success(null)
        val fm = FirebaseMessaging.getInstance()
        fm.token.addOnCompleteListener { t ->
            val token = if (t.isSuccessful) t.result else null
            fm.deleteToken().addOnCompleteListener { result.success(token) }
        }
    }

    /** One chat's notification ("chat-<id>"), all chats' ("chat-") or all (""). */
    private fun clear(tag: String) {
        for (n in shade.activeNotifications) {
            val t = n.tag ?: continue
            if (t == tag || tag.isEmpty() || (tag.endsWith("-") && t.startsWith(tag))) shade.cancel(t, n.id)
        }
    }

    /** A notification was tapped while the app was running. */
    fun opened(intent: Intent) {
        // Before Dart asks, the address waits in the activity's intent.
        if (!dartReady) return
        takeUrl(intent)?.let { channel.invokeMethod("open", it) }
    }

    private fun takeUrl(intent: Intent?): String? {
        // Opened again from the list of recent apps: the old tap does not count.
        val old = intent != null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        val url = intent?.getStringExtra(URL)
        intent?.removeExtra(URL)
        return if (old) null else url
    }

    companion object {
        const val PREFS = "tirlink_push"
        const val ON = "on"
        const val ASKED = "asked"
        const val URL = "tirlink_url"
        const val ASK = 7101
    }
}
