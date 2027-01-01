package io.github.joniexu.jsbridgedemo.window

import android.app.Activity
import android.graphics.Color
import android.view.View
import androidx.core.graphics.Insets
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import com.google.android.material.color.MaterialColors
import com.google.android.material.R as MaterialR

/**
 * 系统栏宿主控制器（JSD-005，契约 v3 §4.5 / §4.6 / §5.3-6）。
 *
 * 职责：
 * - 容器形态开关（v3 §5.3-6 二选一，demo 两种均可演示）：A 非沉浸（默认）——内容区从状态栏下方开始，
 *   系统栏 insets 以 padding 落位，并向子视图派发零值 system bars（WebView 内 CSS `env(safe-area-inset-*)`
 *   为 0，桥回 0，两者一致，同时保证 B→A 后子窗口可重算 padding）；
 *   B 沉浸——内容延伸到状态栏与底部安全区之下，insets **透传**（WebView 内 `env()` 与系统真实安全区一致，
 *   `getSystemBarHeight` 回真实值）；
 * - 记录最近一次系统栏 insets（px），供 `getSystemBarHeight` 换算 CSS 像素（dp）回传（v3 §4.5）；
 * - `setStatusBarStyle(dark)`：切换状态栏文字 / 图标明暗（v3 §4.6），同页面内多次调用以最后一次为准。
 *
 * 契约真源（仓外，只引用不复制）：《电信APP能力接入方案-对外v3.md》§4.5 / §4.6 / §5.3-6。
 */
class SystemBarController(private val activity: Activity) {

    /** 容器形态：false = A 非沉浸（默认，v3 §5.3-6 推荐形态）；true = B 沉浸。 */
    @Volatile
    var immersive: Boolean = false
        private set

    /** 最近一次派发的状态栏高度（px）；主线程 insets 派发时写入，桥 JavaBridge 线程读取。 */
    @Volatile
    private var statusBarPx: Int = 0

    /** 最近一次派发的底部安全区高度（px，系统导航栏 / 手势条 inset）。 */
    @Volatile
    private var bottomPx: Int = 0

    /** 附加到容器根视图：按形态落位 padding 并决定是否消费 insets（替换原 XML fitsSystemWindows）。 */
    fun attach(root: View) {
        ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            statusBarPx = bars.top
            bottomPx = bars.bottom
            if (immersive) {
                view.setPadding(0, 0, 0, 0)
                // 透传：子 WebView 接到真实 insets → env(safe-area-inset-*) 与系统一致（v3 §4.5「两者须一致」）
                insets
            } else {
                view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                // 返回零值 system bars / display cutout 而非 CONSUMED：等价原 fitsSystemWindows 的落位效果（WebView env() 为 0、桥回 0），
                // 同时让既有子窗口的 insets listener 也能收到“零 insets”，确保 B→A 切回时 toolbar padding 可清零。
                WindowInsetsCompat.Builder(insets)
                    .setInsets(WindowInsetsCompat.Type.systemBars(), Insets.NONE)
                    .setInsets(WindowInsetsCompat.Type.displayCutout(), Insets.NONE)
                    .build()
            }
        }
    }

    /**
     * 切换容器形态（v3 §5.3-6 A/B）：立即生效于当前容器（含已开窗口），并重新派发 insets。
     * 切换后页面可重跑 `getSystemBarHeight` 重新获取（契约：横竖屏 / 分屏切换后可重新获取）。
     */
    fun setImmersive(on: Boolean) {
        immersive = on
        // API 35 前：沉浸需取消 DecorView 内边距 + 透明状态栏，内容才延伸到系统栏下；API 35+ 强制 edge-to-edge，此调用无害
        WindowCompat.setDecorFitsSystemWindows(activity.window, !on)
        @Suppress("DEPRECATION") // API 35+ 系统忽略该值；API 35 前沉浸需要透明状态栏
        activity.window.statusBarColor = if (on) Color.TRANSPARENT else surfaceColor()
        activity.window.findViewById<View>(android.R.id.content)?.let { ViewCompat.requestApplyInsets(it) }
    }

    /** 状态栏高度（CSS 像素 = dp）：非沉浸形态恒回 0（v3 §4.5 适用条件）；取 0 或正数，不为负。 */
    fun statusBarHeightDp(): Double = if (immersive) pxToDp(statusBarPx) else 0.0

    /** 底部安全区高度（CSS 像素 = dp）：非沉浸形态恒回 0；无遮挡时为 0。 */
    fun bottomSafeAreaHeightDp(): Double = if (immersive) pxToDp(bottomPx) else 0.0

    /** 状态栏样式（v3 §4.6）：dark = 页面顶部深色背景 → 状态栏文字 / 图标浅色；dark = false → 深色图标。 */
    fun setStatusBarStyle(dark: Boolean) {
        WindowCompat.getInsetsController(activity.window, activity.window.decorView)
            .isAppearanceLightStatusBars = !dark
    }

    /** 当前状态栏图标是否为深色（浅色背景语义）；供冒烟核对。 */
    fun isStatusBarIconsDark(): Boolean =
        WindowCompat.getInsetsController(activity.window, activity.window.decorView)
            .isAppearanceLightStatusBars

    /** 形态与数值描述（日志 / 冒烟用；高度数值非敏感信息）。 */
    fun describe(): String =
        "形态=${if (immersive) "B 沉浸" else "A 非沉浸"}｜状态栏=${statusBarHeightDp()}dp｜底部安全区=${bottomSafeAreaHeightDp()}dp｜图标=${if (isStatusBarIconsDark()) "深" else "浅"}"

    /** px → CSS 像素（dp）：density 非法或 px ≤ 0 时回 0（契约：取 0 或正数）。 */
    private fun pxToDp(px: Int): Double {
        val density = activity.resources.displayMetrics.density.toDouble()
        if (px <= 0 || density <= 0.0) return 0.0
        // 保留两位小数，消除浮点噪声（6 位为精度上限的口径不适用于高度值；CSS 像素 = dp）
        return Math.round(px / density * 100.0) / 100.0
    }

    private fun surfaceColor(): Int =
        MaterialColors.getColor(activity, MaterialR.attr.colorSurface, Color.WHITE)
}
