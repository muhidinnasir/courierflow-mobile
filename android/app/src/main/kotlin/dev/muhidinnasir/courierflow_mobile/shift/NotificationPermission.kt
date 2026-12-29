package dev.muhidinnasir.courierflow_mobile.shift

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build

/** Asks for POST_NOTIFICATIONS, which exists since Android 13. */
class NotificationPermission(private val activity: Activity) : PermissionGate {
    private val waiting = mutableListOf<(Boolean) -> Unit>()

    override fun request(onResult: (granted: Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            activity.checkSelfPermission(PERMISSION) == PackageManager.PERMISSION_GRANTED
        ) {
            onResult(true)
            return
        }
        waiting += onResult
        // Android rejects a second request while the dialog is open.
        if (waiting.size == 1) {
            activity.requestPermissions(arrayOf(PERMISSION), REQUEST_CODE)
        }
    }

    fun onResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_CODE) return
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        val callbacks = waiting.toList()
        waiting.clear()
        callbacks.forEach { it(granted) }
    }

    private companion object {
        const val PERMISSION = Manifest.permission.POST_NOTIFICATIONS
        const val REQUEST_CODE = 4107
    }
}
