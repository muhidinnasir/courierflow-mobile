package dev.muhidinnasir.courierflow_mobile.shift

/** The counts sent from Dart. Has no Android types, so it runs in plain JUnit tests. */
data class ShiftStatus(val activeDeliveries: Int, val waitingChanges: Int) {
    companion object {
        /** Returns null when the arguments do not follow the channel's contract. */
        fun fromArguments(arguments: Any?): ShiftStatus? {
            val map = arguments as? Map<*, *> ?: return null
            val active = map["activeDeliveries"] as? Int ?: return null
            val waiting = map["waitingChanges"] as? Int ?: return null
            if (active < 0 || waiting < 0) return null
            return ShiftStatus(active, waiting)
        }
    }
}
