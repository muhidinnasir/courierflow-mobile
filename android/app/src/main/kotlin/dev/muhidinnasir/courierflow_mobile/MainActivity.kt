package dev.muhidinnasir.courierflow_mobile

import dev.muhidinnasir.courierflow_mobile.shift.NotificationPermission
import dev.muhidinnasir.courierflow_mobile.shift.ShiftNotification
import dev.muhidinnasir.courierflow_mobile.shift.ShiftStatusChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val notificationPermission = NotificationPermission(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ShiftStatusChannel.NAME)
            .setMethodCallHandler(
                ShiftStatusChannel(
                    display = ShiftNotification(applicationContext),
                    permission = notificationPermission,
                ),
            )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ShiftStatusChannel.NAME)
            .setMethodCallHandler(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        notificationPermission.onResult(requestCode, grantResults)
    }
}
