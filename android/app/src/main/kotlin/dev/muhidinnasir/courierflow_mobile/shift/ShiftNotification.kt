package dev.muhidinnasir.courierflow_mobile.shift

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import dev.muhidinnasir.courierflow_mobile.MainActivity
import dev.muhidinnasir.courierflow_mobile.R

/**
 * An ongoing, silent notification while a courier is on shift.
 *
 * It is deliberately not a foreground service. Nothing runs in the background and no
 * location is read, so the app should not ask the system to keep its process alive.
 */
class ShiftNotification(private val context: Context) : ShiftDisplay {
    private val manager = context.getSystemService(NotificationManager::class.java)

    override fun show(status: ShiftStatus) {
        createChannel()
        val resources = context.resources
        val active = resources.getQuantityString(
            R.plurals.shift_active_deliveries,
            status.activeDeliveries,
            status.activeDeliveries,
        )
        val waiting = resources.getQuantityString(
            R.plurals.shift_waiting_changes,
            status.waitingChanges,
            status.waitingChanges,
        )
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        manager.notify(
            NOTIFICATION_ID,
            NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_shift)
                .setContentTitle(context.getString(R.string.shift_title))
                .setContentText(if (status.waitingChanges == 0) active else "$active, $waiting")
                .setContentIntent(open)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setSilent(true)
                .setShowWhen(false)
                .setCategory(NotificationCompat.CATEGORY_STATUS)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .build(),
        )
    }

    override fun hide() = manager.cancel(NOTIFICATION_ID)

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                context.getString(R.string.shift_channel),
                NotificationManager.IMPORTANCE_LOW,
            ).apply { setShowBadge(false) },
        )
    }

    private companion object {
        const val CHANNEL_ID = "shift_status"
        const val NOTIFICATION_ID = 1
    }
}
