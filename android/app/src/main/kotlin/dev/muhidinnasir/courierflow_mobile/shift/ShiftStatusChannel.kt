package dev.muhidinnasir.courierflow_mobile.shift

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

interface ShiftDisplay {
    fun show(status: ShiftStatus)

    fun hide()
}

fun interface PermissionGate {
    /** Calls [onResult] once, at once when nothing has to be asked. */
    fun request(onResult: (granted: Boolean) -> Unit)
}

/** Translates channel calls. What they do is up to [display] and [permission]. */
class ShiftStatusChannel(
    private val display: ShiftDisplay,
    private val permission: PermissionGate,
) : MethodChannel.MethodCallHandler {
    /** Raised by every hide, so an answer to an older permission request is ignored. */
    private var generation = 0

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "show" -> {
                val status = ShiftStatus.fromArguments(call.arguments)
                if (status == null) {
                    result.error("INVALID_ARGUMENTS", "Expected two non-negative counts.", null)
                    return
                }
                val requested = generation
                permission.request { granted ->
                    if (granted && requested == generation) display.show(status)
                    result.success(granted)
                }
            }
            "hide" -> {
                generation++
                display.hide()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val NAME = "dev.muhidinnasir.courierflow/shift"
    }
}
