package io.github.joniexu.jsbridgedemo.log

import android.util.Log
import java.text.SimpleDateFormat
import java.util.ArrayDeque
import java.util.Date
import java.util.Locale

/**
 * 容器调试日志（开发方案 §3.5）：环形缓冲 + 时间戳 + 未读计数 + 同步 logcat。
 *
 * 职责边界：
 * - 只管日志缓冲与未读状态，不持有任何 View；面板 / 徽标的 UI 刷新由 MainActivity 切主线程完成；
 * - `append` 可能来自 JavaBridge 线程或 WebViewClient 后台回调：缓冲与时间格式化在同一把锁内，
 *   `SimpleDateFormat` 非线程安全故不跨线程共享；
 * - 未读：面板关闭期间新增计数，`markRead` 清零；`clear` 同时清缓冲与未读。
 */
class StatusLog(
    private val capacity: Int = DEFAULT_CAPACITY,
    private val clock: () -> Long = System::currentTimeMillis,
    private val logcat: (String) -> Unit = { Log.d(TAG, it) }
) {

    private val lock = Any()
    private val lines = ArrayDeque<String>()
    private val timeFormat = SimpleDateFormat("HH:mm:ss", Locale.US)

    /** 面板关闭期间新增的日志条数（打开面板时调用 [markRead] 清零）。 */
    @Volatile
    var unreadCount: Int = 0
        private set

    /** 当前缓冲行数（≤ capacity）。 */
    val size: Int
        get() = synchronized(lock) { lines.size }

    /** 追加一行：`[HH:mm:ss] message`；空消息忽略；同步写 logcat（原始消息，不含时间戳）。 */
    fun append(message: String) {
        if (message.isEmpty()) return
        logcat(message)
        synchronized(lock) {
            lines.addLast("[${timeFormat.format(Date(clock()))}] $message")
            while (lines.size > capacity) {
                lines.removeFirst()
            }
            // 未读计数在锁内自增：JavaBridge 线程与主线程并发追加时不丢计数（CodeReview F-1）
            unreadCount++
        }
    }

    /** 缓冲快照（不可变副本，供面板渲染）。 */
    fun snapshot(): List<String> = synchronized(lock) { lines.toList() }

    /** 清空缓冲并重置未读。 */
    fun clear() {
        synchronized(lock) { lines.clear() }
        unreadCount = 0
    }

    /** 打开面板时调用：未读清零，缓冲保留。 */
    fun markRead() {
        unreadCount = 0
    }

    companion object {
        const val TAG = "JSBridge"
        const val DEFAULT_CAPACITY = 200
    }
}