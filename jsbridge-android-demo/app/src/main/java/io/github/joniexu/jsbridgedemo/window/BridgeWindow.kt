package io.github.joniexu.jsbridgedemo.window

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.Toast
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.color.MaterialColors
import io.github.joniexu.jsbridgedemo.BuildConfig
import io.github.joniexu.jsbridgedemo.R
import io.github.joniexu.jsbridgedemo.bridge.AmapJsBridge
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig
import io.github.joniexu.jsbridgedemo.location.LocationProvider

/**
 * 一个窗口 = WebView + 绑定该 WebView 的 AmapJsBridge 实例 + 拦截策略（开发方案 §3.3 / §3.4）。
 *
 * 职责：
 * - 每次页面加载注入 loader.js（onPageStarted + onPageFinished 幂等兜底）；
 * - 导航拦截顺序（**前缀拦截先于白名单**，否则 scheme 会被白名单先吞掉）：
 *   ① 主框架 → 命中 interceptPrefixes → 取消加载 + 异步唤端（closeWhenLaunch 成功后异步关窗一次）；
 *   ② http/https → 白名单放行 / 拦截；
 *   ③ 其余 scheme → 拦截并记录；
 * - pop 时 removeView + destroy，避免多 WebView 内存累积；
 * - JSD-003：根布局 rootView = MaterialToolbar（可选，仅返回键 + 标题）+ WebView；是否建栏由 NavBarPolicy 决定
 *   （根窗口永不建栏；pushWindow 窗口按 title / hideBar=1 / h5Title=1 五级规则），导航栏返回键与系统返回键同语义。
 */
class BridgeWindow(
    private val activity: Activity,
    val stack: WindowStack,
    private val loaderSource: String,
    locationProviderProvider: () -> LocationProvider,
    private val onStatus: (String) -> Unit,
    val initialUrl: String,
    val title: String?,
    val headers: Map<String, String>,
    val interceptPrefixes: List<String>,
    val closeWhenLaunch: Boolean,
    val isRoot: Boolean = false
) {

    private val mainHandler = Handler(Looper.getMainLooper())

    val webView: WebView = WebView(activity)

    /** 导航栏决策（JSD-003）：根窗口永不建栏；pushWindow 窗口按 NavBarPolicy 五级规则（PRD 流程 7）。 */
    val navSpec: NavBarPolicy.NavBarSpec =
        if (isRoot) NavBarPolicy.NavBarSpec(false, null, false, "根窗口")
        else NavBarPolicy.resolve(stack.masterNavBarEnabled, title, initialUrl)

    /** 导航栏（有栏窗口才有）；声明在 rootView 之前：rootView 初始化即调用 buildRootView() 赋值本字段（CodeReview F-3）。 */
    private var toolbar: MaterialToolbar? = null

    /** 窗口根布局：MaterialToolbar（可选）+ WebView；WindowStack 以此为单位 add / remove。 */
    val rootView: LinearLayout = buildRootView()

    /** 回调经本窗口 WebView 的 evaluateJavascript 回传 → 天然回到发起窗口。 */
    val bridge: AmapJsBridge = AmapJsBridge(
        activity = activity,
        window = this,
        locationProviderProvider = locationProviderProvider,
        onStatus = onStatus,
        deliver = { callbackId, resultJson -> deliver(callbackId, resultJson) }
    )

    /** 自动关窗只执行一次（防重复命中前缀误关上层收银台）。 */
    var autoClosed: Boolean = false
        private set

    /** 窗口已销毁：迟到的桥回调（如定位超时回调）不得再触碰 WebView（CodeReview F-1）。 */
    @Volatile
    var destroyed: Boolean = false
        private set

    init {
        // JSD-005（v3 §5.3-6 形态 B 沉浸）：有栏窗口的原生导航栏避让状态栏（返回键不被状态栏图标压盖）；
        // 形态 A 下 MainActivity 根已消费 insets（此处收到 0，padding 归零，行为与 JSD-003 等价）。
        // 透传 insets 给 WebView：页面侧 env(safe-area-inset-*) 与系统真实安全区一致（v3 §4.5「两者须一致」）。
        if (navSpec.show) {
            ViewCompat.setOnApplyWindowInsetsListener(rootView) { _, insets ->
                toolbar?.setPadding(0, insets.getInsets(WindowInsetsCompat.Type.systemBars()).top, 0, 0)
                insets
            }
        }
        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            // API 30+ 默认关闭 file 访问，内置自测页需要显式开启
            allowFileAccess = true
            javaScriptCanOpenWindowsAutomatically = false
        }
        webView.addJavascriptInterface(bridge, BridgeConfig.NATIVE_OBJECT)
        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (!request.isForMainFrame) {
                    // iframe 内跳转不拦截
                    return false
                }
                val url = request.url.toString()
                // ① 唤端前缀：先于白名单判断（weixin:// 等无 host，白名单必判 false）
                if (interceptPrefixes.any { url.startsWith(it) }) {
                    onStatus("唤端拦截：${url.take(60)}")
                    mainHandler.post { launchExternal(url) }
                    return true
                }
                val scheme = request.url.scheme?.lowercase()
                return if (scheme == "http" || scheme == "https") {
                    // ② 普通页面：白名单放行 / 拦截
                    if (BridgeConfig.isAllowed(url, BuildConfig.DEBUG)) {
                        onStatus("放行跳转：${request.url.host}")
                        false
                    } else {
                        onStatus("⛔ 已拦截非白名单域名：${request.url.host}")
                        true
                    }
                } else {
                    // ③ 未命中前缀的其他 scheme：不唤端，仅拦截记录
                    onStatus("⛔ 未放行 scheme：$scheme")
                    true
                }
            }

            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
                // DEBUG 虚拟主机（JSD-002 D-16）：https://demo.local/<asset> → assets 内置页面
                if (BuildConfig.DEBUG && request.url.host == BridgeConfig.VIRTUAL_HOST) {
                    val asset = BridgeConfig.virtualAssetFor(request.url.path ?: "")
                    if (asset != null) {
                        // 记录真实请求头：验证 pushWindow headers 仅首次加载附加（脱敏：只记 key 与 Referer）
                        // shouldInterceptRequest 运行在后台线程：状态更新必须切主线程
                        val keys = request.requestHeaders.keys.joinToString(",")
                        val referer = request.requestHeaders["Referer"] ?: ""
                        mainHandler.post { onStatus("虚拟主机命中：$asset｜请求头=[$keys]｜Referer=$referer") }
                        return WebResourceResponse(
                            "text/html", "UTF-8", 200, "OK",
                            mapOf("Access-Control-Allow-Origin" to "*"),
                            activity.assets.open(asset)
                        )
                    }
                }
                return null
            }

            override fun onPageStarted(view: WebView, url: String, favicon: android.graphics.Bitmap?) {
                // 每次页面加载都注入（覆盖跳域名后的新文档）
                injectLoader()
                onStatus("加载中：${url.take(80)}")
            }

            override fun onPageFinished(view: WebView, url: String) {
                // 兜底重注入：loader.js 幂等，页面脚本先于 onPageStarted 注入时不会丢门面
                injectLoader()
                onStatus("已加载：${url.take(80)}")
            }
        }
    }

    /** 构建根布局：有栏时顶部 MaterialToolbar（仅返回键 + 标题），下方 WebView 占满剩余。 */
    private fun buildRootView(): LinearLayout = LinearLayout(activity).apply {
        orientation = LinearLayout.VERTICAL
        layoutParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT
        )
        if (navSpec.show) {
            toolbar = MaterialToolbar(activity).apply {
                // LinearLayout 默认 addView 为 WRAP_CONTENT：必须显式占满宽度，否则右侧透出下层窗口
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                )
                // 显式不透明主题色背景，避免透出下层 WebView
                setBackgroundColor(
                    MaterialColors.getColor(context, com.google.android.material.R.attr.colorSurface, Color.WHITE)
                )
                title = navSpec.title ?: ""
                setNavigationIcon(R.drawable.ic_arrow_back_24)
                navigationContentDescription = activity.getString(R.string.nav_back)
                setNavigationOnClickListener {
                    // 与系统返回键同一语义（PRD D11）：可后退 → 页面侧 history.back()（经 stack.onBackPressed）；否则关闭当前窗口
                    if (!stack.onBackPressed()) activity.finish()
                }
            }.also { addView(it) }
            if (navSpec.followPageTitle) {
                // h5Title=1 模式持续跟随网页标题（含 SPA 路由切换；PRD D8）
                webView.webChromeClient = object : WebChromeClient() {
                    override fun onReceivedTitle(view: WebView, title: String?) {
                        toolbar?.title = title ?: ""
                    }
                }
            }
        }
        // JSD-003：WebView 占导航栏以下全部区域（根布局竖向 weight=1）；在 addView 前设置，不依赖 init 顺序
        webView.layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            0,
            1f
        )
        addView(webView)
    }

    /** 更新本窗口导航栏标题（setTitle 桥）；无栏窗口返回 false（调用方仅记日志，不造栏）。 */
    fun setNavBarTitle(title: String): Boolean {
        val bar = toolbar ?: return false
        bar.title = title
        return true
    }

    /** 首次加载：headers 仅本次附加（契约 §4.3，后续跳转不主动追加）。 */
    fun load() {
        if (headers.isEmpty()) {
            webView.loadUrl(initialUrl)
        } else {
            webView.loadUrl(initialUrl, headers)
        }
    }

    /** 回调结果回传 JS：window.__jsbCallbacks[id](resultJson)；窗口已销毁则丢弃（页面已不存在）。 */
    fun deliver(callbackId: String, resultJson: String) {
        if (destroyed) {
            Log.d("JSBridge", "drop callback for destroyed window: $callbackId")
            return
        }
        val escapedId = callbackId.replace("\\", "\\\\").replace("'", "\\'")
        val js = "(function(){var r=window.${BridgeConfig.CALLBACK_REGISTRY};" +
            "if(r&&r['$escapedId']){r['$escapedId']($resultJson);}})();"
        webView.evaluateJavascript(js, null)
    }

    /** 标记自动关窗（同一窗口只关一次）。 */
    fun markAutoClosed(): Boolean {
        if (autoClosed) return false
        autoClosed = true
        return true
    }

    /** 注入 loader.js（幂等）。 */
    private fun injectLoader() {
        if (loaderSource.isEmpty()) return
        webView.evaluateJavascript(loaderSource, null)
    }

    /** 异步唤端：取消本次加载后把完整链接交系统；成功 → 按 closeWhenLaunch 异步关窗；失败 → Toast 并保留窗口。 */
    private fun launchExternal(url: String) {
        try {
            activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
            onStatus("唤端成功：${url.take(48)}")
            if (closeWhenLaunch && markAutoClosed()) {
                // 不在拦截回调内同步销毁 WebView：再 post 一轮后关窗
                mainHandler.post { stack.pop(this) }
            }
        } catch (e: ActivityNotFoundException) {
            onStatus("唤端失败：未安装对应应用")
            Toast.makeText(activity, "未安装对应应用或无法唤起", Toast.LENGTH_SHORT).show()
        } catch (e: Throwable) {
            onStatus("唤端失败：${e.message}")
            Toast.makeText(activity, "未安装对应应用或无法唤起", Toast.LENGTH_SHORT).show()
        }
    }

    /** 销毁窗口资源（从容器移除后调用）。 */
    fun destroy() {
        destroyed = true
        runCatching { webView.loadUrl("about:blank") }
        runCatching { webView.removeJavascriptInterface(BridgeConfig.NATIVE_OBJECT) }
        runCatching { webView.destroy() }
        Log.d("JSBridge", "window destroyed")
    }
}
