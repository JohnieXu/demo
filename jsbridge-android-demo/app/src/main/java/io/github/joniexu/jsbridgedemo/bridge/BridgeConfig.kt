package io.github.joniexu.jsbridgedemo.bridge

import android.net.Uri

/**
 * 桥契约常量：方法集、注入对象名、回调登记表名、域名白名单。
 *
 * 契约真源（仓外，只引用不复制）：
 * 《电信APP能力接入方案-对外.md》§二/§四/§4.8 + 《高德用车JsBrdige技术文档》
 */
object BridgeConfig {

    /** 原生侧注册到 WebView 的对象名（addJavascriptInterface）。 */
    const val NATIVE_OBJECT = "__amapNative"

    /** JS 侧回调登记表名：原生用 window.__jsbCallbacks[id](resultJson) 回传。 */
    const val CALLBACK_REGISTRY = "__jsbCallbacks"

    /**
     * 已实现方法（5+1）。未实现的方法**不得**出现在 JSBridgeKeys 中，
     * 被调用时按契约 §4.8.3 回回调 { code: -1, errorMsg: "method not implemented" }。
     */
    val SUPPORTED_METHODS = listOf(
        "getCurrentLocation",
        "getSystemInfo",
        "makePhoneCall",
        "setClipboard",
        "setTitle",
        "popWindow"
    )

    /** 页面域名白名单（开发方案 §5.4）：只管页面加载，不管 XHR。 */
    val PAGE_WHITELIST = listOf(
        "ts-h5.ourtour.com",
        "callcenter-test.ctgbs.com",
        "pre-hailing.amap.com",
        "dache1.amap.com",
        "uri.amap.com"
    )

    /** assets 内置页面固定放行。 */
    const val ASSET_PREFIX = "file:///android_asset/"

    /**
     * DEBUG 构建额外放行的联调页面（高德「环境能力测试」页，D05 用）。
     * 非生产形态白名单；生产形态以 PAGE_WHITELIST 六项为准。
     */
    val DEBUG_ONLY_HOSTS = listOf("es.amap.com")

    /** 定位超时：契约要求 4 秒内必须返回；原生侧留 500ms 余量，先于 JS 兜底返回 error="1"。 */
    const val LOCATION_TIMEOUT_MS = 3500L

    /**
     * 判断页面 URL 是否放行。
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