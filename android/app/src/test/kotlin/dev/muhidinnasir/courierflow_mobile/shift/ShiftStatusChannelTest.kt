package dev.muhidinnasir.courierflow_mobile.shift

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ShiftStatusChannelTest {
    private class FakeDisplay : ShiftDisplay {
        var shown: ShiftStatus? = null

        override fun show(status: ShiftStatus) {
            shown = status
        }

        override fun hide() {
            shown = null
        }
    }

    private class RecordedResult : MethodChannel.Result {
        val outcomes = mutableListOf<Any?>()

        override fun success(result: Any?) {
            outcomes += result
        }

        override fun error(code: String, message: String?, details: Any?) {
            outcomes += code
        }

        override fun notImplemented() {
            outcomes += "notImplemented"
        }
    }

    private val display = FakeDisplay()
    private val counts = mapOf("activeDeliveries" to 3, "waitingChanges" to 1)

    private fun call(
        channel: ShiftStatusChannel,
        method: String,
        arguments: Any? = null,
    ) = RecordedResult().also { channel.onMethodCall(MethodCall(method, arguments), it) }

    @Test
    fun `shows the counts when notifications are allowed`() {
        val channel = ShiftStatusChannel(display) { it(true) }
        assertEquals(listOf(true), call(channel, "show", counts).outcomes)
        assertEquals(ShiftStatus(3, 1), display.shown)
    }

    @Test
    fun `shows nothing when notifications are refused`() {
        val channel = ShiftStatusChannel(display) { it(false) }
        assertEquals(listOf(false), call(channel, "show", counts).outcomes)
        assertNull(display.shown)
    }

    @Test
    fun `a shift that ended while the dialog was open stays hidden`() {
        var answer: ((Boolean) -> Unit)? = null
        val channel = ShiftStatusChannel(display) { answer = it }
        val pending = call(channel, "show", counts)
        call(channel, "hide")
        answer!!(true)
        assertNull(display.shown)
        assertEquals(listOf(true), pending.outcomes)
    }

    @Test
    fun `rejects arguments that break the contract`() {
        val channel = ShiftStatusChannel(display) { it(true) }
        val broken = listOf(null, "3", mapOf("activeDeliveries" to 3), counts + ("waitingChanges" to -1))
        for (arguments in broken) {
            assertEquals(
                listOf("INVALID_ARGUMENTS"),
                call(channel, "show", arguments).outcomes,
            )
        }
        assertNull(display.shown)
    }

    @Test
    fun `reports an unknown method`() {
        val channel = ShiftStatusChannel(display) { it(true) }
        assertEquals(listOf("notImplemented"), call(channel, "track").outcomes)
    }
}
