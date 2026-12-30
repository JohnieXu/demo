package io.github.joniexu.jsbridgedemo.bridge

import org.json.JSONArray
import org.json.JSONObject

/**
 * 桥入参解析（纯 Kotlin + org.json，无 Android 依赖；JVM 单测 BridgeParamsTest 覆盖）。
 *
 * 口径（开发方案 §3.6）：
 * - pushWindow：url 必传且为 http/https；headers 为对象或 null；interceptUrls 为数组或 null；其余类型 → -3；
 *   closeWhenLaunch 仅 Boolean true 生效；headers 值与前缀元素做 String.valueOf 宽松转换。
 * - makePhoneCall 兼容 { number } 与裸字符串两种形态。
 */
object BridgeParams {

    sealed class PushWindow {
        data class Ok(
            val url: String,
            val title: String?,
            val headers: Map<String, String>,
            val interceptPrefixes: List<String>,
            val closeWhenLaunch: Boolean
        ) : PushWindow()

        data class Invalid(val code: Int, val errorMessage: String) : PushWindow()
    }

    data class MapNavigation(
        val name: String?,
        val latitude: Double,
        val longitude: Double,
        val coordType: String?
    )

    data class Share(
        val message: String,
        val title: String?,
        val actionUrl: String,
        val icon: String?
    )

    /**
     * 状态栏样式入参（v3 §4.6）：`dark` 必传且必须为 boolean，否则回 null（调用方按 -3 参数错误回调）。
     * 契约语义：true = 页面顶部深色背景（状态栏图标用浅色）；false = 浅色背景（深色图标）。
     */
    fun systemBarStyle(paramsJson: String?): Boolean? {
        val raw = paramsJson?.trim().orEmpty()
        if (raw.isEmpty()) return null
        return try {
            when (val value = JSONObject(raw).opt("dark")) {
                null, org.json.JSONObject.NULL -> null
                is Boolean -> value
                else -> null
            }
        } catch (e: Throwable) {
            null
        }
    }

    /** pushWindow 入参：逐字段按契约校验，违规显式回 -3（参考实现应让宿主方看到契约错误）。 */
    fun pushWindow(paramsJson: String?): PushWindow {
        val obj = obj(paramsJson)

        val url = obj.optString("url").trim()
        if (url.isEmpty() || !isHttpUrl(url)) {
            return PushWindow.Invalid(JsResult.CODE_PARAM, "url 必传且必须为 http/https 链接")
        }

        val headersRaw = obj.opt("headers")
        val headers: Map<String, String> = when {
            headersRaw == null || headersRaw == JSONObject.NULL -> emptyMap()
            headersRaw is JSONObject -> toStringMap(headersRaw)
            else -> return PushWindow.Invalid(JsResult.CODE_PARAM, "headers 必须为对象（Record<string,string>）")
        }

        val interceptRaw = obj.opt("interceptUrls")
        val prefixes: List<String> = when {
            interceptRaw == null || interceptRaw == JSONObject.NULL -> BridgeConfig.DEFAULT_INTERCEPT_PREFIXES
            interceptRaw is JSONArray -> toStringList(interceptRaw)
            else -> return PushWindow.Invalid(JsResult.CODE_PARAM, "interceptUrls 必须为数组（string[]）")
        }

        val title = obj.optString("title").trim().ifEmpty { null }
        val closeWhenLaunch = obj.opt("closeWhenLaunch") == true

        return PushWindow.Ok(url, title, headers, prefixes, closeWhenLaunch)
    }

    /** 取号码：兼容 { number } 与裸字符串两种形态；解析失败回空串。 */
    fun number(paramsJson: String?): String {
        val raw = paramsJson?.trim().orEmpty()
        if (raw.isEmpty()) return ""
        if (raw.startsWith("\"")) {
            return try {
                JSONObject("{\"v\":$raw}").optString("v").trim()
            } catch (e: Throwable) {
                raw.trim('"')
            }
        }
        return try {
            JSONObject(raw).optString("number").trim()
        } catch (e: Throwable) {
            ""
        }
    }

    /** 取字符串字段（缺失 / 非对象回空串）。 */
    fun string(paramsJson: String?, key: String): String = obj(paramsJson).optString(key).trim()

    /** 地图导航入参（v1 §4.5）：latitude / longitude 必须为数字，否则回 null。 */
    fun mapNavigation(paramsJson: String?): MapNavigation? {
        val obj = obj(paramsJson)
        val lat = obj.opt("latitude")
        val lon = obj.opt("longitude")
        if (lat !is Number || lon !is Number) return null
        return MapNavigation(
            name = obj.optString("name").trim().ifEmpty { null },
            latitude = lat.toDouble(),
            longitude = lon.toDouble(),
            coordType = obj.optString("coordType").trim().ifEmpty { null }
        )
    }

    /** 分享入参（v1 §4.10.4）：message 与 actionUrl 必传，否则回 null。 */
    fun share(paramsJson: String?): Share? {
        val obj = obj(paramsJson)
        val message = obj.optString("message").trim()
        val actionUrl = obj.optString("actionUrl").trim()
        if (message.isEmpty() || actionUrl.isEmpty()) return null
        return Share(
            message = message,
            title = obj.optString("title").trim().ifEmpty { null },
            actionUrl = actionUrl,
            icon = obj.optString("icon").trim().ifEmpty { null }
        )
    }

    // ---------- 内部工具 ----------

    private fun obj(json: String?): JSONObject {
        val raw = json?.trim().orEmpty()
        if (raw.isEmpty()) return JSONObject()
        return try {
            JSONObject(raw)
        } catch (e: Throwable) {
            JSONObject()
        }
    }

    private val HTTP_SCHEME = Regex("^(?i)https?://.+")

    /** scheme 前缀匹配（宽松）：含中文 / 空格的合法链接交给 WebView 处理，不因严格 URI 解析误判为 -3（CodeReview F-2）。 */
    private fun isHttpUrl(url: String): Boolean = HTTP_SCHEME.matches(url)

    private fun toStringMap(source: JSONObject): Map<String, String> {
        val map = LinkedHashMap<String, String>()
        val keys = source.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            val value = source.opt(key)
            if (value != null && value != JSONObject.NULL) {
                map[key] = value.toString()
            }
        }
        return map
    }

    private fun toStringList(array: JSONArray): List<String> {
        val list = ArrayList<String>(array.length())
        for (i in 0 until array.length()) {
            val value = array.opt(i)
            if (value != null && value != JSONObject.NULL) {
                list.add(value.toString())
            }
        }
        return list
    }
}
