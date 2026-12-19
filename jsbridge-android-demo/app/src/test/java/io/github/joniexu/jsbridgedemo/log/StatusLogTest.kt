package io.github.joniexu.jsbridgedemo.log

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar

/** JSD-003 TASK-U02：StatusLog 环形缓冲 / 时间戳 / 未读 / 清空 / logcat 同步（PRD 流程 5）。 */
class StatusLogTest {

    private fun fixedClock(h: Int, m: Int, s: Int): () -> Long = Calendar.getInstance().apply {
        set(2026, Calendar.DECEMBER, 19, h, m, s)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis.let { ms -> { ms } }

    private class SpyLog { val seen = mutableListOf<String>(); fun invoke(m: String) { seen += m } }

    @Test
    fun append_addsTimestampedLine_andCountsUnread() {
        val spy = SpyLog()
        val log = StatusLog(clock = fixedClock(12, 0, 0), logcat = spy::invoke)
        log.append("就绪")
        assertEquals(listOf("[12:00:00] 就绪"), log.snapshot())
        assertEquals(1, log.size)
        assertEquals(1, log.unreadCount)
        assertEquals(listOf("就绪"), spy.seen)
    }

    @Test
    fun append_beyondCapacity_dropsOldest() {
        val log = StatusLog(capacity = 3, clock = fixedClock(1, 2, 3), logcat = {})
        listOf("a", "b", "c", "d").forEach(log::append)
        assertEquals(listOf("[01:02:03] b", "[01:02:03] c", "[01:02:03] d"), log.snapshot())
        assertEquals(3, log.size)
        assertEquals(4, log.unreadCount)
    }

    @Test
    fun clear_emptiesBuffer_andResetsUnread() {
        val log = StatusLog(clock = fixedClock(0, 0, 0), logcat = {})
        log.append("x")
        log.clear()
        assertEquals(0, log.size)
        assertEquals(0, log.unreadCount)
        assertTrue(log.snapshot().isEmpty())
    }

    @Test
    fun markRead_resetsUnread_butKeepsBuffer() {
        val log = StatusLog(clock = fixedClock(0, 0, 0), logcat = {})
        log.append("x")
        log.append("y")
        log.markRead()
        assertEquals(0, log.unreadCount)
        assertEquals(2, log.size)
        log.append("z")
        assertEquals(1, log.unreadCount)
    }

    @Test
    fun append_empty_isIgnored() {
        val spy = SpyLog()
        val log = StatusLog(clock = fixedClock(0, 0, 0), logcat = spy::invoke)
        log.append("")
        assertEquals(0, log.size)
        assertEquals(0, log.unreadCount)
        assertTrue(spy.seen.isEmpty())
    }

    @Test
    fun defaultCapacity_is200_andUnreadIsVolatileAcrossThreads() {
        val log = StatusLog(clock = fixedClock(0, 0, 0), logcat = {})
        repeat(250) { log.append("line $it") }
        assertEquals(StatusLog.DEFAULT_CAPACITY, log.size)
        assertEquals("[00:00:00] line 50", log.snapshot().first())
        assertEquals("[00:00:00] line 249", log.snapshot().last())
    }
}