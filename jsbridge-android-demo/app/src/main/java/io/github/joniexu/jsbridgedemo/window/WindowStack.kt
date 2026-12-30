package io.github.joniexu.jsbridgedemo.window

import android.app.Activity
import android.widget.FrameLayout
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig
import io.github.joniexu.jsbridgedemo.bridge.BridgeParams
import io.github.joniexu.jsbridgedemo.location.LocationProvider

/**
 * 窗口栈（开发方案 §3.3）：单 Activity 内多 WebView。
 *
 * - 根窗口：默认前缀 + closeWhenLaunch=false（容器级 tel:/weixin:// 等放行，v2 §5.1）；
 * - pushWindow 窗口：按入参；
 * - pop(window) 关闭指定窗口；栈空 → 关闭容器；
 * - 返回键：top 可后退 → goBack；栈 >1 → 弹栈；否则交还容器 finish。
 */
class WindowStack(
    private val activity: Activity,
    private val container: FrameLayout,
    private val loaderSource: String,
    private val locationProviderProvider: () -> LocationProvider,
    private val onStatus: (String) -> Unit,
    private val onEmpty: () -> Unit
) {

    private val windows = ArrayList<BridgeWindow>()

    /** 调试面板「pushWindow 导航栏」总闸（JSD-003 REQ-012）：只影响之后新开的窗口；默认开；会话内有效。 */
    @Volatile
    var masterNavBarEnabled: Boolean = true

    /** 系统栏宿主控制器（JSD-005，v3 §4.5/§4.6/§5.3-6）：容器形态 A/B 开关 + 高度记录 + 状态栏样式。 */
    val systemBars: SystemBarController = SystemBarController(activity)

    val size: Int get() = windows.size
    val top: BridgeWindow? get() = windows.lastOrNull()

    /** 根窗口：按入口默认 URL 创建，挂默认前缀、closeWhenLaunch=false。 */
    fun pushRoot(url: String): BridgeWindow {
        val window = create(
            initialUrl = url,
            title = null,
            headers = emptyMap(),
            interceptPrefixes = BridgeConfig.DEFAULT_INTERCEPT_PREFIXES,
            closeWhenLaunch = false,
            isRoot = true
        )
        window.load()
        onStatus("窗口栈：${windows.size}（根窗口）")
        return window
    }

    /** pushWindow 新窗口（v2 §4.3）：headers 仅首次加载附加。 */
    fun push(params: BridgeParams.PushWindow.Ok): BridgeWindow {
        val window = create(
            initialUrl = params.url,
            title = params.title,
            headers = params.headers,
            interceptPrefixes = params.interceptPrefixes,
            closeWhenLaunch = params.closeWhenLaunch,
            isRoot = false
        )
        // 记录导航栏决策与 headers（脱敏：仅 key 列表与 Referer 值）
        val spec = window.navSpec
        val nav = if (spec.show) {
            "有（${spec.reason}${if (spec.followPageTitle) "，跟随网页标题" else ""}）"
        } else {
            "无（${spec.reason}）"
        }
        val headerKeys = params.headers.keys.joinToString(",")
        val referer = params.headers["Referer"] ?: params.headers["referer"] ?: ""
        onStatus("pushWindow 开窗：${hostOf(params.url)}｜导航栏=$nav｜前缀=${params.interceptPrefixes}｜自动关窗=${params.closeWhenLaunch}｜headers=[$headerKeys]｜Referer=$referer")
        window.load()
        onStatus("窗口栈：${windows.size}")
        return window
    }

    /** 关闭指定窗口（popWindow / 自动关窗）；栈空且 notifyEmpty → 关闭容器。 */
    fun pop(window: BridgeWindow, notifyEmpty: Boolean = true) {
        val index = windows.indexOf(window)
        if (index < 0) return
        windows.removeAt(index)
        container.removeView(window.rootView)
        window.destroy()
        onStatus("窗口栈：${windows.size}（已关闭 1 个窗口）")
        if (windows.isEmpty() && notifyEmpty) {
            onEmpty()
        }
    }

    /** 返回键：top 可后退则后退；栈 >1 弹栈；否则 false（容器 finish）。 */
    fun onBackPressed(): Boolean {
        val current = top ?: return false
        // 真机实测（Redmi K30 / Android 12 WebView，JSD-003 U04）：JS 触发的跨文档导航后 canGoBack() 可能仍为 false，
        // 但 copyBackForwardList() 已记录历史（index=1/2）；以后退列表为准，保证「可后退则后退」（PRD D11）
        val history = current.webView.copyBackForwardList()
        val canBack = history.currentIndex > 0
        onStatus("返回键：栈=${windows.size}｜可后退=$canBack｜历史=${history.currentIndex}/${history.size}")
        if (canBack) {
            // 同一现象下 webView.goBack() 亦可能 no-op（真机实测）；页面侧 history.back() 可靠，
            // 且与 v2 §5.3-3「H5 页面内部返回由 history.back() 处理」口径一致
            current.webView.evaluateJavascript("history.back();", null)
            return true
        }
        if (windows.size > 1) {
            pop(current)
            return true
        }
        return false
    }

    /** 重置为根窗口并加载 url（地址栏「加载」/「重载默认页」）；弹空不触发关容器。 */
    fun reset(url: String): BridgeWindow {
        while (windows.isNotEmpty()) {
            pop(windows.last(), notifyEmpty = false)
        }
        return pushRoot(url)
    }

    /** 容器销毁时释放全部窗口（避免 WebView 与 CDP 目标残留）。 */
    fun dispose() {
        while (windows.isNotEmpty()) {
            pop(windows.last(), notifyEmpty = false)
        }
    }

    private fun create(
        initialUrl: String,
        title: String?,
        headers: Map<String, String>,
        interceptPrefixes: List<String>,
        closeWhenLaunch: Boolean,
        isRoot: Boolean
    ): BridgeWindow {
        val window = BridgeWindow(
            activity = activity,
            stack = this,
            loaderSource = loaderSource,
            locationProviderProvider = locationProviderProvider,
            onStatus = onStatus,
            initialUrl = initialUrl,
            title = title,
            headers = headers,
            interceptPrefixes = interceptPrefixes,
            closeWhenLaunch = closeWhenLaunch,
            isRoot = isRoot
        )
        windows.add(window)
        container.addView(window.rootView)
        return window
    }

    private fun hostOf(url: String): String = runCatching { android.net.Uri.parse(url).host ?: "" }.getOrDefault("")
}
