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

    val size: Int get() = windows.size
    val top: BridgeWindow? get() = windows.lastOrNull()

    /** 根窗口：按入口默认 URL 创建，挂默认前缀、closeWhenLaunch=false。 */
    fun pushRoot(url: String): BridgeWindow {
        val window = create(
            initialUrl = url,
            title = null,
            headers = emptyMap(),
            interceptPrefixes = BridgeConfig.DEFAULT_INTERCEPT_PREFIXES,
            closeWhenLaunch = false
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
            closeWhenLaunch = params.closeWhenLaunch
        )
        params.title?.let { activity.title = it }
        // 状态栏记录 headers（脱敏：仅 key 列表与 Referer 值）
        val headerKeys = params.headers.keys.joinToString(",")
        val referer = params.headers["Referer"] ?: params.headers["referer"] ?: ""
        onStatus("pushWindow 开窗：${hostOf(params.url)}｜前缀=${params.interceptPrefixes}｜自动关窗=${params.closeWhenLaunch}｜headers=[$headerKeys]｜Referer=$referer")
        window.load()
        onStatus("窗口栈：${windows.size}")
        return window
    }

    /** 关闭指定窗口（popWindow / 自动关窗）；栈空且 notifyEmpty → 关闭容器。 */
    fun pop(window: BridgeWindow, notifyEmpty: Boolean = true) {
        val index = windows.indexOf(window)
        if (index < 0) return
        windows.removeAt(index)
        container.removeView(window.webView)
        window.destroy()
        onStatus("窗口栈：${windows.size}（已关闭 1 个窗口）")
        if (windows.isEmpty() && notifyEmpty) {
            onEmpty()
        }
    }

    /** 返回键：top 可后退则后退；栈 >1 弹栈；否则 false（容器 finish）。 */
    fun onBackPressed(): Boolean {
        val current = top ?: return false
        if (current.webView.canGoBack()) {
            current.webView.goBack()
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
        closeWhenLaunch: Boolean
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
            closeWhenLaunch = closeWhenLaunch
        )
        windows.add(window)
        container.addView(window.webView)
        return window
    }

    private fun hostOf(url: String): String = runCatching { android.net.Uri.parse(url).host ?: "" }.getOrDefault("")
}