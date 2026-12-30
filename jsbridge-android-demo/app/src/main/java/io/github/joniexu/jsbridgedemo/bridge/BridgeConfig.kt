package io.github.joniexu.jsbridgedemo.bridge

import android.net.Uri

/**
 * 桥契约常量：方法集、注入对象名、回调登记表名、默认唤端前缀、域名白名单、入口常量。
 *
 * 契约真源（仓外，只引用不复制）：
 * 《电信APP能力接入方案-对外v3.md》§二/§四/§5.1（v2 基准内容 v3 未改动）+ 《…-对外v1.md》§4.3–4.10
 * + v3 新增 §4.5/§4.6 + 《高德用车JsBrdige技术文档》
 */
object BridgeConfig {

    /** 原生侧注册到每个 WebView 的对象名（addJavascriptInterface，每窗口独立实例）。 */
    const val NATIVE_OBJECT = "__amapNative"

    /** JS 侧回调登记表名：原生用 window.__jsbCallbacks[id](resultJson) 回传。 */
    const val CALLBACK_REGISTRY = "__jsbCallbacks"

    /**
     * 已实现方法（14 项 = v2 四项 + v1 八项扩展 + v3 两项，JSD-005 前为 12 项）。
     * 未实现的方法（pay / tradePay 等）**不得**出现在 JSBridgeKeys 中，被调用时回
     * { code: -1, errorMessage: "method not implemented" }。
     */
    val SUPPORTED_METHODS = listOf(
        "makePhoneCall",
        "getCurrentLocation",
        "pushWindow",
        "popWindow",
        "setClipboard",
        "hideKeyboard",
        "openMapNavigation",
        "getSystemInfo",
        "getAppName",
        "setTitle",
        "openShare",
        "getAuthData",
        // v3 两项（JSD-005）：状态栏 / 安全区高度 + 状态栏样式（我方扩展方法，高德无）
        "getSystemBarHeight",
        "setSystemBarStyle"
    )

    /** v2 §4.3 默认唤端前缀：未传 / null 时取此值；`alipay` 同时匹配 alipay:// 与 alipays://。 */
    val DEFAULT_INTERCEPT_PREFIXES = listOf("alipay", "weixin", "sms", "tel")

    /** 页面域名白名单（开发方案 §3.9）：只管主框架 http(s) 页面加载，不管 XHR。 */
    val PAGE_WHITELIST = listOf(
        "ts-h5.ourtour.com",
        "pre-h5.ourtour.com",
        "pro-h5.ourtour.com",
        "callcenter-test.ctgbs.com",
        "callcenter.ctgbs.com",
        // C 端联调登录页为 IP（按 host 匹配，端口不限，demo 口径）
        "101.132.149.149",
        "pre-hailing.amap.com",
        "dache1.amap.com",
        "uri.amap.com"
        // TODO(JSD-002 TBD-1)：支付中转页 / 重定向域名待双方确认后在此补充
    )

    /** assets 内置页面固定放行。 */
    const val ASSET_PREFIX = "file:///android_asset/"

    /** DEBUG 构建额外放行的联调页面：高德「环境能力测试」页 + 自测用虚拟 https 主机（见 VIRTUAL_HOST）。 */
    val DEBUG_ONLY_HOSTS = listOf("es.amap.com", VIRTUAL_HOST)

    /**
     * 自测用虚拟 https 主机（JSD-002 D-16，仅 DEBUG）：契约要求 pushWindow.url 为 http/https，
     * assets 的 file:// 无法作为开窗目标；DEBUG 构建用 shouldInterceptRequest 把
     * https://demo.local/<asset> 映射到 assets 内置页面（见 BridgeWindow.shouldInterceptRequest）。
     */
    const val VIRTUAL_HOST = "demo.local"

    /** 虚拟主机可映射的 assets 页面白名单（防路径穿越）。 */
    val VIRTUAL_ASSETS = setOf("test.html", "pay-transit.html", "bridge-demo.html")

    /** 虚拟主机路径 → assets 文件名；不在白名单回 null。 */
    fun virtualAssetFor(path: String): String? {
        val name = path.trimStart('/').substringBefore('/')
        return if (name in VIRTUAL_ASSETS) name else null
    }

    /** 定位超时：契约要求 4 秒内必须返回；原生侧留 500ms 余量，先于 JS 兜底返回 error="1"。 */
    const val LOCATION_TIMEOUT_MS = 3500L

    // ---------- 入口常量（开发方案 §3.2） ----------

    const val EXTRA_ENTRY = "entry"
    const val ENTRY_SELF_TEST = "self_test"
    const val ENTRY_TELECOM_H5 = "telecom_h5"
    const val SELF_TEST_URL = ASSET_PREFIX + "test.html"
    const val TELECOM_LOGIN_URL = "http://101.132.149.149:9000/fjwelfare/#/login"

    /** 按入口决定默认 URL；缺省 / 未知按自测页。 */
    fun defaultUrlFor(entry: String?): String =
        if (entry == ENTRY_TELECOM_H5) TELECOM_LOGIN_URL else SELF_TEST_URL

    /**
     * 判断页面 URL 是否放行（地址栏加载、pushWindow.url、主框架导航三处校验）。
     * @param debug 是否为 DEBUG 构建（决定是否启用联调额外白名单）
     */
    fun isAllowed(url: String, debug: Boolean): Boolean {
        val trimmed = url.trim()
        if (trimmed.isEmpty()) return false
        if (trimmed.startsWith(ASSET_PREFIX)) return true
        if (trimmed == "about:blank") return true
        val host = Uri.parse(trimmed).host?.lowercase() ?: return false
        if (host in PAGE_WHITELIST) return true
        if (debug && host in DEBUG_ONLY_HOSTS) return true
        return false
    }
}
